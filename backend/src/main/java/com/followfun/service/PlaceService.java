package com.followfun.service;

import com.fasterxml.jackson.core.JsonProcessingException;
import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.followfun.api.dto.PlaceDtos.PlaceResponse;
import com.followfun.config.AppProperties;
import java.math.BigDecimal;
import java.math.RoundingMode;
import java.net.URI;
import java.time.Duration;
import java.time.YearMonth;
import java.time.format.DateTimeFormatter;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.function.Supplier;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.data.redis.core.StringRedisTemplate;
import org.springframework.http.HttpHeaders;
import org.springframework.http.MediaType;
import org.springframework.http.client.SimpleClientHttpRequestFactory;
import org.springframework.stereotype.Service;
import org.springframework.util.LinkedMultiValueMap;
import org.springframework.util.MultiValueMap;
import org.springframework.web.client.RestClient;
import org.springframework.web.util.UriComponentsBuilder;

@Service
public class PlaceService {

    private static final Logger LOGGER = LoggerFactory.getLogger(PlaceService.class);
    private static final int RESULT_LIMIT = 12;
    private static final String AMAP_RESIDENTIAL_TYPES = "120000";
    private static final DateTimeFormatter MONTH_FORMATTER = DateTimeFormatter.ofPattern("yyyyMM");

    private final AppProperties appProperties;
    private final ObjectMapper objectMapper;
    private final StringRedisTemplate redisTemplate;
    private final RestClient restClient;

    public PlaceService(
            AppProperties appProperties,
            ObjectMapper objectMapper,
            StringRedisTemplate redisTemplate
    ) {
        this.appProperties = appProperties;
        this.objectMapper = objectMapper;
        this.redisTemplate = redisTemplate;

        SimpleClientHttpRequestFactory requestFactory = new SimpleClientHttpRequestFactory();
        requestFactory.setConnectTimeout(8000);
        requestFactory.setReadTimeout(8000);
        this.restClient = RestClient.builder()
                .requestFactory(requestFactory)
                .defaultHeader(HttpHeaders.ACCEPT_LANGUAGE, "zh-CN,zh;q=0.9,en;q=0.5")
                .defaultHeader(HttpHeaders.USER_AGENT, "FollowFun/1.0 followfun-app")
                .build();
    }

    public List<PlaceResponse> search(String query) {
        String normalizedQuery = query == null ? "" : query.trim();
        if (normalizedQuery.length() < 2) {
            return List.of();
        }

        String cacheKey = "places:search:v1:" + normalizedQuery.toLowerCase(Locale.ROOT);
        List<PlaceResponse> cached = readCache(cacheKey);
        if (cached != null) {
            return cached;
        }

        List<PlaceResponse> places = callAmap(() -> searchAmap(normalizedQuery));
        if (places.isEmpty()) {
            places = searchOsm(normalizedQuery);
        }
        places = limit(dedupe(places));
        writeCache(cacheKey, places);
        return places;
    }

    public List<PlaceResponse> nearby(BigDecimal latitude, BigDecimal longitude) {
        if (latitude == null || longitude == null) {
            return List.of();
        }

        String cacheKey = "places:nearby:v1:"
                + latitude.setScale(3, RoundingMode.HALF_UP).toPlainString()
                + ":"
                + longitude.setScale(3, RoundingMode.HALF_UP).toPlainString();
        List<PlaceResponse> cached = readCache(cacheKey);
        if (cached != null) {
            return cached;
        }

        PlaceResponse anchor = new PlaceResponse(
                "当前位置",
                "当前定位点",
                latitude,
                longitude,
                "current"
        );
        List<PlaceResponse> places = new ArrayList<>();
        places.add(anchor);

        List<PlaceResponse> nearby = callAmap(() -> nearbyAmap(latitude, longitude));
        if (nearby.isEmpty()) {
            nearby = nearbyOsm(latitude, longitude, "当前位置");
        }
        places.addAll(nearby);
        places = limit(dedupe(places));
        writeCache(cacheKey, places);
        return places;
    }

    private List<PlaceResponse> callAmap(Supplier<List<PlaceResponse>> call) {
        if (!canUseAmap()) {
            return List.of();
        }
        if (!reserveAmapCall()) {
            markAmapQuotaExhausted();
            return List.of();
        }
        try {
            return call.get();
        } catch (RuntimeException exception) {
            LOGGER.warn("Amap place request failed; falling back to OSM", exception);
            return List.of();
        }
    }

    private List<PlaceResponse> searchAmap(String query) {
        URI uri = UriComponentsBuilder.fromHttpUrl("https://restapi.amap.com/v3/place/text")
                .queryParam("key", amapKey())
                .queryParam("keywords", query)
                .queryParam("types", AMAP_RESIDENTIAL_TYPES)
                .queryParam("citylimit", "false")
                .queryParam("offset", RESULT_LIMIT)
                .queryParam("page", 1)
                .queryParam("extensions", "all")
                .build()
                .encode()
                .toUri();
        JsonNode root = restClient.get().uri(uri).retrieve().body(JsonNode.class);
        if (!isAmapSuccess(root)) {
            handleAmapError(root);
            return List.of();
        }
        return parseAmapPois(root.path("pois"), "search");
    }

    private List<PlaceResponse> nearbyAmap(BigDecimal latitude, BigDecimal longitude) {
        Coordinate gcj = wgs84ToGcj02(latitude.doubleValue(), longitude.doubleValue());
        URI uri = UriComponentsBuilder.fromHttpUrl("https://restapi.amap.com/v3/place/around")
                .queryParam("key", amapKey())
                .queryParam("location", gcj.longitude() + "," + gcj.latitude())
                .queryParam("types", AMAP_RESIDENTIAL_TYPES)
                .queryParam("radius", nearbyRadiusMeters())
                .queryParam("sortrule", "distance")
                .queryParam("offset", RESULT_LIMIT)
                .queryParam("page", 1)
                .queryParam("extensions", "all")
                .build()
                .encode()
                .toUri();
        JsonNode root = restClient.get().uri(uri).retrieve().body(JsonNode.class);
        if (!isAmapSuccess(root)) {
            handleAmapError(root);
            return List.of();
        }
        return parseAmapPois(root.path("pois"), "nearby");
    }

    private List<PlaceResponse> parseAmapPois(JsonNode pois, String source) {
        if (pois == null || !pois.isArray()) {
            return List.of();
        }

        List<PlaceResponse> places = new ArrayList<>();
        for (JsonNode poi : pois) {
            String name = cleanText(poi.path("name").asText(null));
            String location = cleanText(poi.path("location").asText(null));
            if (name == null || location == null) {
                continue;
            }
            String[] parts = location.split(",");
            if (parts.length != 2) {
                continue;
            }
            BigDecimal gcjLongitude = parseDecimal(parts[0]);
            BigDecimal gcjLatitude = parseDecimal(parts[1]);
            if (gcjLatitude == null || gcjLongitude == null) {
                continue;
            }

            Coordinate wgs = gcj02ToWgs84(gcjLatitude.doubleValue(), gcjLongitude.doubleValue());
            places.add(new PlaceResponse(
                    name,
                    buildAmapAddress(poi),
                    decimal(wgs.latitude()),
                    decimal(wgs.longitude()),
                    source
            ));
        }
        return places;
    }

    private List<PlaceResponse> searchOsm(String query) {
        try {
            URI uri = UriComponentsBuilder.fromHttpUrl("https://nominatim.openstreetmap.org/search")
                    .queryParam("q", query)
                    .queryParam("format", "jsonv2")
                    .queryParam("addressdetails", 1)
                    .queryParam("limit", 8)
                    .queryParam("countrycodes", "cn")
                    .build()
                    .encode()
                    .toUri();
            JsonNode root = restClient.get().uri(uri).retrieve().body(JsonNode.class);
            if (root == null || !root.isArray()) {
                return List.of();
            }

            List<PlaceResponse> places = new ArrayList<>();
            for (JsonNode item : root) {
                BigDecimal latitude = decimalFromNode(item.path("lat"));
                BigDecimal longitude = decimalFromNode(item.path("lon"));
                if (latitude == null || longitude == null) {
                    continue;
                }

                String displayName = cleanText(item.path("display_name").asText(null));
                String title = firstNonBlank(
                        cleanText(item.path("name").asText(null)),
                        displayTitle(displayName),
                        "位置点"
                );
                places.add(new PlaceResponse(
                        title,
                        buildOsmAddress(item, displayName),
                        latitude,
                        longitude,
                        "search"
                ));
            }
            return places;
        } catch (RuntimeException exception) {
            LOGGER.warn("OSM search request failed", exception);
            return List.of();
        }
    }

    private List<PlaceResponse> nearbyOsm(BigDecimal latitude, BigDecimal longitude, String anchorTitle) {
        try {
            String query = """
                    [out:json][timeout:8];
                    (
                      node(around:%d,%s,%s)["place"~"^(neighbourhood|quarter|suburb)$"];
                      way(around:%d,%s,%s)["place"~"^(neighbourhood|quarter|suburb)$"];
                      relation(around:%d,%s,%s)["place"~"^(neighbourhood|quarter|suburb)$"];
                      node(around:%d,%s,%s)["landuse"="residential"]["name"];
                      way(around:%d,%s,%s)["landuse"="residential"]["name"];
                      relation(around:%d,%s,%s)["landuse"="residential"]["name"];
                      node(around:%d,%s,%s)["building"~"^(apartments|residential)$"]["name"];
                      way(around:%d,%s,%s)["building"~"^(apartments|residential)$"]["name"];
                      node(around:650,%s,%s)["railway"="subway_entrance"];
                      node(around:650,%s,%s)["highway"="bus_stop"];
                      node(around:650,%s,%s)["amenity"];
                      node(around:650,%s,%s)["shop"];
                      node(around:650,%s,%s)["tourism"];
                      way(around:650,%s,%s)["amenity"];
                      way(around:650,%s,%s)["shop"];
                      way(around:650,%s,%s)["tourism"];
                    );
                    out center 24;
                    """.formatted(
                    nearbyRadiusMeters(), latitude, longitude,
                    nearbyRadiusMeters(), latitude, longitude,
                    nearbyRadiusMeters(), latitude, longitude,
                    nearbyRadiusMeters(), latitude, longitude,
                    nearbyRadiusMeters(), latitude, longitude,
                    nearbyRadiusMeters(), latitude, longitude,
                    nearbyRadiusMeters(), latitude, longitude,
                    nearbyRadiusMeters(), latitude, longitude,
                    latitude, longitude,
                    latitude, longitude,
                    latitude, longitude,
                    latitude, longitude,
                    latitude, longitude,
                    latitude, longitude,
                    latitude, longitude,
                    latitude, longitude
            );
            MultiValueMap<String, String> form = new LinkedMultiValueMap<>();
            form.add("data", query);
            JsonNode root = restClient.post()
                    .uri("https://overpass-api.de/api/interpreter")
                    .contentType(MediaType.APPLICATION_FORM_URLENCODED)
                    .body(form)
                    .retrieve()
                    .body(JsonNode.class);
            JsonNode elements = root == null ? null : root.path("elements");
            if (elements == null || !elements.isArray()) {
                return List.of();
            }

            List<NearbyCandidate> candidates = new ArrayList<>();
            for (JsonNode item : elements) {
                JsonNode center = item.path("center");
                BigDecimal itemLatitude = decimalFromNode(item.hasNonNull("lat") ? item.path("lat") : center.path("lat"));
                BigDecimal itemLongitude = decimalFromNode(item.hasNonNull("lon") ? item.path("lon") : center.path("lon"));
                if (itemLatitude == null || itemLongitude == null) {
                    continue;
                }

                JsonNode tags = item.path("tags");
                String title = nearbyTitle(tags, anchorTitle);
                if (title == null) {
                    continue;
                }

                double distance = distanceMeters(
                        latitude.doubleValue(),
                        longitude.doubleValue(),
                        itemLatitude.doubleValue(),
                        itemLongitude.doubleValue()
                );
                String label = nearbyLabel(tags);
                candidates.add(new NearbyCandidate(
                        distance,
                        new PlaceResponse(
                                title,
                                formatDistance(distance) + " · " + label,
                                itemLatitude,
                                itemLongitude,
                                "nearby"
                        )
                ));
            }
            candidates.sort(Comparator.comparingDouble(NearbyCandidate::distance));
            return candidates.stream().map(NearbyCandidate::place).toList();
        } catch (RuntimeException exception) {
            LOGGER.warn("OSM nearby request failed", exception);
            return List.of();
        }
    }

    private boolean canUseAmap() {
        return amapKey() != null && !amapKey().isBlank() && !isAmapQuotaExhausted();
    }

    private boolean reserveAmapCall() {
        int quota = amapMonthlyQuota();
        if (quota <= 0) {
            return false;
        }
        try {
            Long used = redisTemplate.opsForValue().increment(amapUsageKey());
            redisTemplate.expire(amapUsageKey(), Duration.ofDays(45));
            return used != null && used <= quota;
        } catch (RuntimeException exception) {
            LOGGER.warn("Failed to update Amap usage counter; allowing request without cached quota state", exception);
            return true;
        }
    }

    private boolean isAmapQuotaExhausted() {
        try {
            return Boolean.parseBoolean(redisTemplate.opsForValue().get(amapQuotaExhaustedKey()));
        } catch (RuntimeException exception) {
            return false;
        }
    }

    private void markAmapQuotaExhausted() {
        try {
            redisTemplate.opsForValue().set(amapQuotaExhaustedKey(), "true", Duration.ofDays(45));
        } catch (RuntimeException exception) {
            LOGGER.warn("Failed to mark Amap quota exhausted", exception);
        }
    }

    private boolean isAmapSuccess(JsonNode root) {
        return root != null && "1".equals(root.path("status").asText());
    }

    private void handleAmapError(JsonNode root) {
        String info = root == null ? "" : root.path("info").asText("");
        String infocode = root == null ? "" : root.path("infocode").asText("");
        String signal = (info + " " + infocode).toUpperCase(Locale.ROOT);
        if (signal.contains("LIMIT") || signal.contains("QUOTA") || signal.contains("OVER")) {
            markAmapQuotaExhausted();
        }
        LOGGER.warn("Amap place request returned status=0, info={}, infocode={}", info, infocode);
    }

    private List<PlaceResponse> readCache(String key) {
        try {
            String json = redisTemplate.opsForValue().get(key);
            if (json == null || json.isBlank()) {
                return null;
            }
            return objectMapper.readValue(
                    json,
                    objectMapper.getTypeFactory().constructCollectionType(List.class, PlaceResponse.class)
            );
        } catch (JsonProcessingException | RuntimeException exception) {
            LOGGER.warn("Failed to read place cache", exception);
            return null;
        }
    }

    private void writeCache(String key, List<PlaceResponse> places) {
        if (places == null || places.isEmpty()) {
            return;
        }
        try {
            redisTemplate.opsForValue().set(key, objectMapper.writeValueAsString(places), cacheTtl());
        } catch (JsonProcessingException | RuntimeException exception) {
            LOGGER.warn("Failed to write place cache", exception);
        }
    }

    private List<PlaceResponse> dedupe(List<PlaceResponse> places) {
        Map<String, PlaceResponse> deduped = new LinkedHashMap<>();
        for (PlaceResponse place : places) {
            String key = place.title().toLowerCase(Locale.ROOT)
                    + "_"
                    + place.latitude().setScale(5, RoundingMode.HALF_UP).toPlainString()
                    + "_"
                    + place.longitude().setScale(5, RoundingMode.HALF_UP).toPlainString();
            deduped.putIfAbsent(key, place);
        }
        return new ArrayList<>(deduped.values());
    }

    private List<PlaceResponse> limit(List<PlaceResponse> places) {
        return places.stream().limit(RESULT_LIMIT).toList();
    }

    private String buildAmapAddress(JsonNode poi) {
        return firstNonBlank(
                cleanText(poi.path("address").asText(null)),
                joinNonBlank(" · ",
                        cleanText(poi.path("pname").asText(null)),
                        cleanText(poi.path("cityname").asText(null)),
                        cleanText(poi.path("adname").asText(null)),
                        cleanText(poi.path("type").asText(null))
                ),
                "高德地点"
        );
    }

    private String buildOsmAddress(JsonNode item, String displayName) {
        JsonNode address = item.path("address");
        List<String> parts = new ArrayList<>();
        for (String key : List.of("city", "town", "county", "suburb", "neighbourhood", "road")) {
            String value = cleanText(address.path(key).asText(null));
            if (value != null) {
                parts.add(value);
            }
        }
        if (!parts.isEmpty()) {
            return String.join(" · ", parts.stream().limit(4).toList());
        }
        if (displayName == null || displayName.isBlank()) {
            return "OpenStreetMap 地点";
        }
        String[] chunks = displayName.split(",");
        List<String> fallback = new ArrayList<>();
        for (int i = 1; i < chunks.length && fallback.size() < 4; i++) {
            String chunk = cleanText(chunks[i]);
            if (chunk != null) {
                fallback.add(chunk);
            }
        }
        return fallback.isEmpty() ? "OpenStreetMap 地点" : String.join(" · ", fallback);
    }

    private String nearbyTitle(JsonNode tags, String anchorTitle) {
        String name = firstNonBlank(
                cleanText(tags.path("name:zh").asText(null)),
                cleanText(tags.path("name").asText(null))
        );
        if (name != null) {
            if ("subway_entrance".equals(tags.path("railway").asText())) {
                String normalizedName = name
                        .replace("出口", "")
                        .replace("口", "")
                        .trim();
                if (!normalizedName.isBlank() && !name.contains(anchorTitle) && name.length() <= 4) {
                    return anchorTitle + normalizedName + "口";
                }
            }
            return name;
        }

        if ("subway_entrance".equals(tags.path("railway").asText())) {
            String ref = firstNonBlank(
                    cleanText(tags.path("ref").asText(null)),
                    cleanText(tags.path("entrance").asText(null))
            );
            if (ref != null) {
                String normalizedRef = ref
                        .replaceAll("(?i)exit", "")
                        .replace("出口", "")
                        .replace("口", "")
                        .trim();
                if (!normalizedRef.isBlank()) {
                    return anchorTitle + normalizedRef + "口";
                }
            }
            return anchorTitle + "出口";
        }
        return null;
    }

    private String nearbyLabel(JsonNode tags) {
        if (hasResidentialTag(tags)) {
            return "住宅小区";
        }
        if ("subway_entrance".equals(tags.path("railway").asText())) {
            return "地铁出入口";
        }
        if ("bus_stop".equals(tags.path("highway").asText())) {
            return "公交站";
        }
        if (tags.hasNonNull("amenity")) {
            return "附近设施";
        }
        if (tags.hasNonNull("shop")) {
            return "附近商户";
        }
        if (tags.hasNonNull("tourism")) {
            return "附近景点";
        }
        return "附近位置点";
    }

    private boolean hasResidentialTag(JsonNode tags) {
        String place = tags.path("place").asText("");
        return "neighbourhood".equals(place)
                || "quarter".equals(place)
                || "suburb".equals(place)
                || "residential".equals(tags.path("landuse").asText())
                || "apartments".equals(tags.path("building").asText())
                || "residential".equals(tags.path("building").asText());
    }

    private String displayTitle(String displayName) {
        if (displayName == null || displayName.isBlank()) {
            return null;
        }
        return cleanText(displayName.split(",")[0]);
    }

    private BigDecimal decimalFromNode(JsonNode node) {
        if (node == null || node.isMissingNode() || node.isNull()) {
            return null;
        }
        return parseDecimal(node.asText());
    }

    private BigDecimal parseDecimal(String value) {
        String text = cleanText(value);
        if (text == null) {
            return null;
        }
        try {
            return new BigDecimal(text);
        } catch (NumberFormatException exception) {
            return null;
        }
    }

    private BigDecimal decimal(double value) {
        return BigDecimal.valueOf(value).setScale(7, RoundingMode.HALF_UP);
    }

    private String cleanText(String value) {
        if (value == null) {
            return null;
        }
        String trimmed = value.trim();
        return trimmed.isEmpty() || "[]".equals(trimmed) ? null : trimmed;
    }

    private String firstNonBlank(String... values) {
        for (String value : values) {
            if (value != null && !value.isBlank()) {
                return value;
            }
        }
        return null;
    }

    private String joinNonBlank(String delimiter, String... values) {
        List<String> parts = new ArrayList<>();
        for (String value : values) {
            if (value != null && !value.isBlank()) {
                parts.add(value);
            }
        }
        return parts.isEmpty() ? null : String.join(delimiter, parts);
    }

    private String formatDistance(double meters) {
        if (meters < 1000) {
            return Math.round(meters) + "米附近";
        }
        return String.format(Locale.ROOT, "%.1f公里附近", meters / 1000);
    }

    private double distanceMeters(double fromLat, double fromLng, double toLat, double toLng) {
        double earthRadiusMeters = 6371000;
        double dLat = Math.toRadians(toLat - fromLat);
        double dLng = Math.toRadians(toLng - fromLng);
        double a = Math.sin(dLat / 2) * Math.sin(dLat / 2)
                + Math.cos(Math.toRadians(fromLat))
                * Math.cos(Math.toRadians(toLat))
                * Math.sin(dLng / 2)
                * Math.sin(dLng / 2);
        return earthRadiusMeters * 2 * Math.atan2(Math.sqrt(a), Math.sqrt(1 - a));
    }

    private Coordinate wgs84ToGcj02(double latitude, double longitude) {
        if (isOutsideChina(latitude, longitude)) {
            return new Coordinate(latitude, longitude);
        }
        double dLat = transformLatitude(longitude - 105.0, latitude - 35.0);
        double dLng = transformLongitude(longitude - 105.0, latitude - 35.0);
        double radLat = latitude / 180.0 * Math.PI;
        double magic = Math.sin(radLat);
        magic = 1 - 0.00669342162296594323 * magic * magic;
        double sqrtMagic = Math.sqrt(magic);
        dLat = (dLat * 180.0) / ((6335552.717000426 * 1.0) / (magic * sqrtMagic) * Math.PI);
        dLng = (dLng * 180.0) / (6378245.0 / sqrtMagic * Math.cos(radLat) * Math.PI);
        return new Coordinate(latitude + dLat, longitude + dLng);
    }

    private Coordinate gcj02ToWgs84(double latitude, double longitude) {
        if (isOutsideChina(latitude, longitude)) {
            return new Coordinate(latitude, longitude);
        }
        Coordinate gcj = wgs84ToGcj02(latitude, longitude);
        return new Coordinate(latitude * 2 - gcj.latitude(), longitude * 2 - gcj.longitude());
    }

    private boolean isOutsideChina(double latitude, double longitude) {
        return longitude < 72.004 || longitude > 137.8347 || latitude < 0.8293 || latitude > 55.8271;
    }

    private double transformLatitude(double x, double y) {
        double ret = -100.0 + 2.0 * x + 3.0 * y + 0.2 * y * y + 0.1 * x * y
                + 0.2 * Math.sqrt(Math.abs(x));
        ret += (20.0 * Math.sin(6.0 * x * Math.PI) + 20.0 * Math.sin(2.0 * x * Math.PI)) * 2.0 / 3.0;
        ret += (20.0 * Math.sin(y * Math.PI) + 40.0 * Math.sin(y / 3.0 * Math.PI)) * 2.0 / 3.0;
        ret += (160.0 * Math.sin(y / 12.0 * Math.PI) + 320 * Math.sin(y * Math.PI / 30.0)) * 2.0 / 3.0;
        return ret;
    }

    private double transformLongitude(double x, double y) {
        double ret = 300.0 + x + 2.0 * y + 0.1 * x * x + 0.1 * x * y
                + 0.1 * Math.sqrt(Math.abs(x));
        ret += (20.0 * Math.sin(6.0 * x * Math.PI) + 20.0 * Math.sin(2.0 * x * Math.PI)) * 2.0 / 3.0;
        ret += (20.0 * Math.sin(x * Math.PI) + 40.0 * Math.sin(x / 3.0 * Math.PI)) * 2.0 / 3.0;
        ret += (150.0 * Math.sin(x / 12.0 * Math.PI) + 300.0 * Math.sin(x / 30.0 * Math.PI)) * 2.0 / 3.0;
        return ret;
    }

    private String amapKey() {
        AppProperties.Amap amap = placesConfig().amap();
        return amap == null ? null : amap.key();
    }

    private int amapMonthlyQuota() {
        AppProperties.Amap amap = placesConfig().amap();
        return amap == null ? 0 : amap.monthlyQuota();
    }

    private int nearbyRadiusMeters() {
        int radius = placesConfig().nearbyRadiusMeters();
        return radius > 0 ? radius : 1200;
    }

    private Duration cacheTtl() {
        int ttlDays = placesConfig().cacheTtlDays();
        return Duration.ofDays(ttlDays > 0 ? ttlDays : 14);
    }

    private AppProperties.Places placesConfig() {
        AppProperties.Places places = appProperties.places();
        if (places != null) {
            return places;
        }
        return new AppProperties.Places(1200, 14, new AppProperties.Amap("", 5000));
    }

    private String amapUsageKey() {
        return "places:amap:usage:" + YearMonth.now().format(MONTH_FORMATTER);
    }

    private String amapQuotaExhaustedKey() {
        return "places:amap:quota-exhausted:" + YearMonth.now().format(MONTH_FORMATTER);
    }

    private record NearbyCandidate(double distance, PlaceResponse place) {
    }

    private record Coordinate(double latitude, double longitude) {
    }
}

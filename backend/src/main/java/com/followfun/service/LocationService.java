package com.followfun.service;

import com.followfun.api.dto.LocationDtos.ParticipantLocationResponse;
import com.followfun.api.dto.LocationDtos.ShareLocationRequest;
import com.followfun.common.BizException;
import com.followfun.common.ErrorCode;
import com.followfun.config.AppProperties;
import com.followfun.domain.entity.ActivityEntity;
import com.followfun.domain.entity.ActivityParticipantEntity;
import com.followfun.domain.entity.CheckinRecordEntity;
import com.followfun.domain.entity.UserEntity;
import com.followfun.domain.enums.CheckinResult;
import com.followfun.domain.enums.ParticipantStatus;
import com.followfun.repository.ActivityParticipantRepository;
import com.followfun.repository.ActivityRepository;
import com.followfun.repository.CheckinRecordRepository;
import com.followfun.repository.UserRepository;
import jakarta.persistence.EntityManager;
import jakarta.persistence.PersistenceContext;
import java.math.BigDecimal;
import java.math.RoundingMode;
import java.time.Duration;
import java.time.LocalDateTime;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import org.springframework.data.redis.core.StringRedisTemplate;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.util.StringUtils;

@Service
public class LocationService {

    private final AppProperties appProperties;
    private final ActivityRepository activityRepository;
    private final ActivityParticipantRepository participantRepository;
    private final UserRepository userRepository;
    private final CheckinRecordRepository checkinRecordRepository;
    private final StringRedisTemplate redisTemplate;
    private final PointsService pointsService;

    @PersistenceContext
    private EntityManager entityManager;

    public LocationService(
            AppProperties appProperties,
            ActivityRepository activityRepository,
            ActivityParticipantRepository participantRepository,
            UserRepository userRepository,
            CheckinRecordRepository checkinRecordRepository,
            StringRedisTemplate redisTemplate,
            PointsService pointsService
    ) {
        this.appProperties = appProperties;
        this.activityRepository = activityRepository;
        this.participantRepository = participantRepository;
        this.userRepository = userRepository;
        this.checkinRecordRepository = checkinRecordRepository;
        this.redisTemplate = redisTemplate;
        this.pointsService = pointsService;
    }

    public ParticipantLocationResponse shareLocation(Long activityId, ShareLocationRequest request) {
        if (request.userId() == null || request.latitude() == null || request.longitude() == null) {
            throw new BizException(ErrorCode.BAD_REQUEST, "位置上报参数不完整");
        }
        assertParticipant(activityId, request.userId());
        UserEntity user = getUser(request.userId());
        String value = request.latitude() + "," + request.longitude() + ","
                + (request.accuracyMeters() == null ? "" : request.accuracyMeters()) + ","
                + LocalDateTime.now();
        redisTemplate.opsForHash().put(locationKey(activityId), String.valueOf(request.userId()), value);
        redisTemplate.expire(locationKey(activityId), Duration.ofMinutes(10));
        return new ParticipantLocationResponse(
                request.userId(),
                resolveDisplayName(user),
                request.latitude(),
                request.longitude(),
                null,
                LocalDateTime.now().toString(),
                isAttended(activityId, request.userId())
        );
    }

    public List<ParticipantLocationResponse> listParticipantLocations(Long activityId, Long userId) {
        assertParticipant(activityId, userId);
        Map<Object, Object> entries = redisTemplate.opsForHash().entries(locationKey(activityId));
        return entries.entrySet().stream()
                .map(entry -> toLocationResponse(activityId, entry.getKey().toString(), entry.getValue().toString()))
                .flatMap(Optional::stream)
                .toList();
    }

    @Transactional(noRollbackFor = BizException.class)
    public void autoCheckin(Long activityId, Long userId) {
        ActivityEntity activity = getActivity(activityId);
        ActivityParticipantEntity participant = assertParticipant(activityId, userId);
        String raw = (String) redisTemplate.opsForHash().get(locationKey(activityId), String.valueOf(userId));
        if (!StringUtils.hasText(raw)) {
            throw new BizException(ErrorCode.CHECKIN_REJECTED, "请先共享当前位置后再打卡");
        }
        String[] parts = raw.split(",");
        BigDecimal latitude = new BigDecimal(parts[0]);
        BigDecimal longitude = new BigDecimal(parts[1]);
        BigDecimal accuracy = parts.length >= 3 && StringUtils.hasText(parts[2]) ? new BigDecimal(parts[2]) : null;
        CheckinDecision decision = judgeCheckin(activity, latitude, longitude, accuracy);

        CheckinRecordEntity record = new CheckinRecordEntity();
        record.setActivityId(activityId);
        record.setUserId(userId);
        record.setLatitude(latitude);
        record.setLongitude(longitude);
        record.setAccuracyMeters(accuracy);
        record.setDistanceMeters(decision.distanceMeters());
        record.setResult(decision.result());
        record.setFailureReason(decision.failureReason());
        checkinRecordRepository.save(record);

        if (decision.result() == CheckinResult.FAILED) {
            throw new BizException(ErrorCode.CHECKIN_REJECTED, decision.failureReason());
        }

        participant.setAttended(true);
        participant.setCheckinTime(LocalDateTime.now());
        participant.setCheckinDistanceMeters(decision.distanceMeters());
        participant.setStatus(decision.result() == CheckinResult.LATE ? ParticipantStatus.LATE : ParticipantStatus.ARRIVED);
        participantRepository.save(participant);
        pointsService.releaseForActivity(userId, activityId);
    }

    private CheckinDecision judgeCheckin(ActivityEntity activity, BigDecimal latitude, BigDecimal longitude, BigDecimal accuracy) {
        LocalDateTime now = LocalDateTime.now();
        LocalDateTime windowStart = activity.getActivityDate().minusMinutes(appProperties.checkin().beforeMinutes());
        LocalDateTime windowEnd = activity.getActivityDate().plusMinutes(appProperties.checkin().afterMinutes());
        if (!appProperties.checkin().skipTimeWindowCheck()
                && (now.isBefore(windowStart) || now.isAfter(windowEnd))) {
            return CheckinDecision.failed("不在允许打卡时间窗口内");
        }
        if (!appProperties.checkin().skipAccuracyCheck()
                && accuracy != null
                && accuracy.compareTo(BigDecimal.valueOf(appProperties.checkin().accuracyThresholdMeters())) > 0) {
            return CheckinDecision.failed("定位精度不足，请重新定位");
        }
        if (activity.getLatitude() == null || activity.getLongitude() == null) {
            return CheckinDecision.failed("活动未配置集合点，无法定位打卡");
        }

        BigDecimal distance = calculateDistanceMeters(activity, latitude, longitude);
        if (distance.compareTo(BigDecimal.valueOf(activity.getCheckinDistanceMeters())) > 0) {
            return new CheckinDecision(CheckinResult.FAILED, distance, "距离集合点过远");
        }
        LocalDateTime punctualEnd = activity.getActivityDate().plusMinutes(appProperties.checkin().punctualAfterMinutes());
        CheckinResult result = now.isAfter(punctualEnd) ? CheckinResult.LATE : CheckinResult.SUCCESS;
        return new CheckinDecision(result, distance, null);
    }

    private BigDecimal calculateDistanceMeters(ActivityEntity activity, BigDecimal latitude, BigDecimal longitude) {
        Number distance = (Number) entityManager.createNativeQuery("""
                        select ST_DistanceSphere(
                            ST_MakePoint(:activityLng, :activityLat),
                            ST_MakePoint(:userLng, :userLat)
                        )
                        """)
                .setParameter("activityLng", activity.getLongitude())
                .setParameter("activityLat", activity.getLatitude())
                .setParameter("userLng", longitude)
                .setParameter("userLat", latitude)
                .getSingleResult();
        return BigDecimal.valueOf(distance.doubleValue()).setScale(2, RoundingMode.HALF_UP);
    }

    private Optional<ParticipantLocationResponse> toLocationResponse(Long activityId, String userIdText, String raw) {
        String[] parts = raw.split(",");
        if (parts.length < 4) {
            return Optional.empty();
        }
        Long userId = Long.valueOf(userIdText);
        UserEntity user = getUser(userId);
        return Optional.of(new ParticipantLocationResponse(
                userId,
                resolveDisplayName(user),
                new BigDecimal(parts[0]),
                new BigDecimal(parts[1]),
                null,
                parts[3],
                isAttended(activityId, userId)
        ));
    }

    private ActivityParticipantEntity assertParticipant(Long activityId, Long userId) {
        return participantRepository.findByActivityIdAndUserId(activityId, userId)
                .filter(participant -> participant.getStatus() != ParticipantStatus.REJECTED
                        && participant.getStatus() != ParticipantStatus.QUIT)
                .orElseThrow(() -> new BizException(ErrorCode.FORBIDDEN, "\u4f60\u8fd8\u4e0d\u662f\u8be5\u6d3b\u52a8\u6709\u6548\u6210\u5458\uff0c\u65e0\u6cd5\u6253\u5361"));
    }

    private boolean isAttended(Long activityId, Long userId) {
        return participantRepository.findByActivityIdAndUserId(activityId, userId)
                .map(ActivityParticipantEntity::getAttended)
                .orElse(false);
    }

    private ActivityEntity getActivity(Long activityId) {
        return activityRepository.findById(activityId)
                .orElseThrow(() -> new BizException(ErrorCode.NOT_FOUND, "活动不存在"));
    }

    private UserEntity getUser(Long userId) {
        return userRepository.findById(userId)
                .orElseThrow(() -> new BizException(ErrorCode.NOT_FOUND, "用户不存在"));
    }

    private String locationKey(Long activityId) {
        return "activity:location:" + activityId;
    }

    private String resolveDisplayName(UserEntity user) {
        return StringUtils.hasText(user.getDisplayName()) ? user.getDisplayName() : user.getUsername();
    }

    private record CheckinDecision(CheckinResult result, BigDecimal distanceMeters, String failureReason) {
        static CheckinDecision failed(String reason) {
            return new CheckinDecision(CheckinResult.FAILED, null, reason);
        }
    }
}

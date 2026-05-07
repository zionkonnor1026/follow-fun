package com.followfun.config;

import org.springframework.boot.context.properties.ConfigurationProperties;

@ConfigurationProperties(prefix = "app")
public record AppProperties(
        Security security,
        Points points,
        Checkin checkin,
        Storage storage,
        Places places
) {
    public record Security(String jwtSecret, long jwtExpiration, String devSmsCode) {
    }

    public record Points(int initialPoints, int dailySignInPoints) {
    }

    public record Checkin(
            int defaultRadiusMeters,
            int accuracyThresholdMeters,
            int beforeMinutes,
            int afterMinutes,
            int punctualAfterMinutes,
            boolean skipTimeWindowCheck,
            boolean skipAccuracyCheck
    ) {
    }

    public record Storage(
            String endpoint,
            String accessKey,
            String secretKey,
            String publicBucket,
            String privateBucket,
            long presignedUrlExpireMinutes
    ) {
    }

    public record Places(
            int nearbyRadiusMeters,
            int cacheTtlDays,
            Amap amap
    ) {
    }

    public record Amap(String key, int monthlyQuota) {
    }
}

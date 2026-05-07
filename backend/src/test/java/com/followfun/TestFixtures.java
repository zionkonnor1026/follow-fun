package com.followfun;

import com.followfun.config.AppProperties;
import com.followfun.domain.entity.ActivityEntity;
import com.followfun.domain.entity.ActivityParticipantEntity;
import com.followfun.domain.entity.PointsAccountEntity;
import com.followfun.domain.entity.PointsFreezeEntity;
import com.followfun.domain.entity.UserEntity;
import com.followfun.domain.enums.ActivityStatus;
import com.followfun.domain.enums.ParticipantStatus;
import com.followfun.domain.enums.PointsFreezeStatus;
import java.math.BigDecimal;
import java.time.LocalDateTime;

public final class TestFixtures {

    private TestFixtures() {
    }

    public static AppProperties appProperties() {
        return new AppProperties(
                new AppProperties.Security("followfun_test_secret_key_change_me_32bytes", 86400000L, "123456"),
                new AppProperties.Points(100, 20),
                new AppProperties.Checkin(200, 100, 30, 30, 10, true, true),
                new AppProperties.Storage("http://127.0.0.1:9000", "minio", "minio",
                        "public", "private", 30),
                new AppProperties.Places(1200, 14, new AppProperties.Amap("", 5000))
        );
    }

    public static UserEntity user(Long id) {
        UserEntity user = new UserEntity();
        user.setId(id);
        user.setUsername("user" + id);
        user.setDisplayName("用户" + id);
        user.setPhone("1380000000" + id);
        user.setEmail("user" + id + "@example.com");
        user.setRealNameVerified(false);
        return user;
    }

    public static ActivityEntity activity(Long id, Long creatorId) {
        ActivityEntity activity = new ActivityEntity();
        activity.setId(id);
        activity.setCreatorId(creatorId);
        activity.setName("测试活动");
        activity.setDescription("一起测试");
        activity.setActivityDate(LocalDateTime.now().plusMinutes(5));
        activity.setContractPoints(20);
        activity.setLatitude(new BigDecimal("34.0000000"));
        activity.setLongitude(new BigDecimal("108.0000000"));
        activity.setCheckinDistanceMeters(200);
        activity.setStatus(ActivityStatus.RECRUITING);
        return activity;
    }

    public static ActivityParticipantEntity participant(Long id, Long activityId, Long userId, ParticipantStatus status) {
        ActivityParticipantEntity participant = new ActivityParticipantEntity();
        participant.setId(id);
        participant.setActivityId(activityId);
        participant.setUserId(userId);
        participant.setStatus(status);
        participant.setQuitRequested(false);
        participant.setAttended(false);
        return participant;
    }

    public static PointsAccountEntity pointsAccount(Long userId, int available, int frozen) {
        PointsAccountEntity account = new PointsAccountEntity();
        account.setId(userId);
        account.setUserId(userId);
        account.setAvailablePoints(available);
        account.setFrozenPoints(frozen);
        account.setTotalEarnedPoints(available + frozen);
        account.setTotalPenaltyPoints(0);
        return account;
    }

    public static PointsFreezeEntity pointsFreeze(Long userId, Long activityId, int amount, PointsFreezeStatus status) {
        PointsFreezeEntity freeze = new PointsFreezeEntity();
        freeze.setId(1L);
        freeze.setUserId(userId);
        freeze.setActivityId(activityId);
        freeze.setAmount(amount);
        freeze.setStatus(status);
        freeze.setIdempotencyKey("activity-freeze:" + activityId + ":" + userId);
        return freeze;
    }
}

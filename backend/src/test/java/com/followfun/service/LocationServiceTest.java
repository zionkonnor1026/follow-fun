package com.followfun.service;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import com.followfun.TestFixtures;
import com.followfun.api.dto.LocationDtos.ShareLocationRequest;
import com.followfun.common.BizException;
import com.followfun.domain.entity.ActivityEntity;
import com.followfun.domain.entity.ActivityParticipantEntity;
import com.followfun.domain.entity.CheckinRecordEntity;
import com.followfun.domain.enums.CheckinResult;
import com.followfun.domain.enums.ParticipantStatus;
import com.followfun.repository.ActivityParticipantRepository;
import com.followfun.repository.ActivityRepository;
import com.followfun.repository.CheckinRecordRepository;
import com.followfun.repository.UserRepository;
import java.lang.reflect.Method;
import java.math.BigDecimal;
import java.time.LocalDateTime;
import java.util.Optional;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.ArgumentCaptor;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.data.redis.core.HashOperations;
import org.springframework.data.redis.core.StringRedisTemplate;
import org.springframework.transaction.annotation.Transactional;

@ExtendWith(MockitoExtension.class)
class LocationServiceTest {

    @Mock
    private ActivityRepository activityRepository;

    @Mock
    private ActivityParticipantRepository participantRepository;

    @Mock
    private UserRepository userRepository;

    @Mock
    private CheckinRecordRepository checkinRecordRepository;

    @Mock
    private StringRedisTemplate redisTemplate;

    @Mock
    private HashOperations<String, Object, Object> hashOperations;

    @Mock
    private PointsService pointsService;

    private LocationService locationService;

    @BeforeEach
    void setUp() {
        locationService = new LocationService(
                TestFixtures.appProperties(),
                activityRepository,
                participantRepository,
                userRepository,
                checkinRecordRepository,
                redisTemplate,
                pointsService
        );
    }

    @Test
    void shareLocationShouldRejectMissingCoordinate() {
        assertThatThrownBy(() -> locationService.shareLocation(
                10L,
                new ShareLocationRequest(1L, null, BigDecimal.ONE, null, null)
        ))
                .isInstanceOf(BizException.class)
                .hasMessage("位置上报参数不完整");
    }

    @Test
    void autoCheckinShouldRejectWhenNoLocationWasShared() {
        ActivityEntity activity = TestFixtures.activity(10L, 1L);
        ActivityParticipantEntity participant =
                TestFixtures.participant(1L, 10L, 2L, ParticipantStatus.APPROVED);
        when(activityRepository.findById(10L)).thenReturn(Optional.of(activity));
        when(participantRepository.findByActivityIdAndUserId(10L, 2L)).thenReturn(Optional.of(participant));
        when(redisTemplate.opsForHash()).thenReturn(hashOperations);
        when(hashOperations.get("activity:location:10", "2")).thenReturn(null);

        assertThatThrownBy(() -> locationService.autoCheckin(10L, 2L))
                .isInstanceOf(BizException.class)
                .hasMessage("请先共享当前位置后再打卡");

        verify(checkinRecordRepository, never()).save(org.mockito.ArgumentMatchers.any());
    }

    @Test
    void autoCheckinShouldPersistFailedRecordWhenActivityHasNoCheckinPoint() {
        ActivityEntity activity = TestFixtures.activity(10L, 1L);
        activity.setLatitude(null);
        activity.setLongitude(null);
        activity.setActivityDate(LocalDateTime.now().plusMinutes(5));
        ActivityParticipantEntity participant =
                TestFixtures.participant(1L, 10L, 2L, ParticipantStatus.APPROVED);
        when(activityRepository.findById(10L)).thenReturn(Optional.of(activity));
        when(participantRepository.findByActivityIdAndUserId(10L, 2L)).thenReturn(Optional.of(participant));
        when(redisTemplate.opsForHash()).thenReturn(hashOperations);
        when(hashOperations.get("activity:location:10", "2"))
                .thenReturn("34.0000000,108.0000000,20,2026-04-30T15:00:00");

        assertThatThrownBy(() -> locationService.autoCheckin(10L, 2L))
                .isInstanceOf(BizException.class)
                .hasMessage("活动未配置集合点，无法定位打卡");

        ArgumentCaptor<CheckinRecordEntity> recordCaptor = ArgumentCaptor.forClass(CheckinRecordEntity.class);
        verify(checkinRecordRepository).save(recordCaptor.capture());
        assertThat(recordCaptor.getValue().getResult()).isEqualTo(CheckinResult.FAILED);
        assertThat(recordCaptor.getValue().getFailureReason()).isEqualTo("活动未配置集合点，无法定位打卡");
    }

    @Test
    void autoCheckinShouldNotRollbackEvidenceForBusinessFailure() throws NoSuchMethodException {
        Method method = LocationService.class.getMethod("autoCheckin", Long.class, Long.class);
        Transactional transactional = method.getAnnotation(Transactional.class);

        assertThat(transactional).isNotNull();
        assertThat(transactional.noRollbackFor()).contains(BizException.class);
    }
}

package com.followfun.service;

import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import com.followfun.TestFixtures;
import com.followfun.api.dto.ActivityDtos.ActivityCreateRequest;
import com.followfun.common.BizException;
import com.followfun.domain.entity.ActivityEntity;
import com.followfun.domain.entity.ActivityParticipantEntity;
import com.followfun.domain.entity.UserEntity;
import com.followfun.domain.enums.ParticipantStatus;
import com.followfun.repository.ActivityParticipantRepository;
import com.followfun.repository.ActivityRepository;
import com.followfun.repository.UserRepository;
import java.math.BigDecimal;
import java.time.LocalDateTime;
import java.util.List;
import java.util.Optional;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

@ExtendWith(MockitoExtension.class)
class ActivityServiceTest {

    @Mock
    private ActivityRepository activityRepository;

    @Mock
    private ActivityParticipantRepository participantRepository;

    @Mock
    private UserRepository userRepository;

    @Mock
    private PointsService pointsService;

    @Mock
    private ChatService chatService;

    private ActivityService activityService;

    @BeforeEach
    void setUp() {
        activityService = new ActivityService(
                TestFixtures.appProperties(),
                activityRepository,
                participantRepository,
                userRepository,
                pointsService,
                chatService
        );
    }

    @Test
    void createShouldRejectWhenLocationIsMissing() {
        ActivityCreateRequest request = new ActivityCreateRequest(
                1L,
                "爬山",
                "翠华山",
                LocalDateTime.now().plusDays(1).toString(),
                BigDecimal.TEN,
                null,
                null,
                null,
                null,
                null,
                null,
                null,
                null,
                null,
                null,
                null,
                null,
                null,
                true
        );

        assertThatThrownBy(() -> activityService.create(request))
                .isInstanceOf(BizException.class)
                .hasMessage("集合点经纬度不能为空");
    }

    @Test
    void createShouldCreateOwnerParticipantAndChatRoom() {
        UserEntity creator = TestFixtures.user(1L);
        when(userRepository.findById(1L)).thenReturn(Optional.of(creator));
        when(activityRepository.save(any(ActivityEntity.class))).thenAnswer(invocation -> {
            ActivityEntity activity = invocation.getArgument(0);
            activity.setId(10L);
            return activity;
        });
        when(participantRepository.findByActivityIdOrderByCreatedAtAsc(10L)).thenReturn(List.of());

        ActivityCreateRequest request = new ActivityCreateRequest(
                1L,
                "爬山",
                "翠华山",
                LocalDateTime.now().plusDays(1).toString(),
                BigDecimal.valueOf(20),
                null,
                "集合点",
                "用户当前位置",
                new BigDecimal("34.0000000"),
                new BigDecimal("108.0000000"),
                null,
                null,
                null,
                null,
                null,
                null,
                null,
                200,
                true
        );

        activityService.create(request);

        verify(participantRepository).save(any(ActivityParticipantEntity.class));
        verify(chatService).ensureRoom(any(ActivityEntity.class));
        verify(chatService).syncMember(10L, 1L);
    }

    @Test
    void joinShouldFreezePointsCreateParticipantAndSyncChatMember() {
        ActivityEntity activity = TestFixtures.activity(10L, 1L);
        when(activityRepository.findById(10L)).thenReturn(Optional.of(activity));
        when(participantRepository.findByActivityIdAndUserId(10L, 2L)).thenReturn(Optional.empty());

        activityService.join(10L, 2L);

        verify(pointsService).freezeForActivity(2L, 10L, 20);
        verify(participantRepository).save(any(ActivityParticipantEntity.class));
        verify(chatService).syncMember(10L, 2L);
    }

    @Test
    void joinShouldRejectDuplicateParticipant() {
        ActivityEntity activity = TestFixtures.activity(10L, 1L);
        ActivityParticipantEntity participant =
                TestFixtures.participant(1L, 10L, 2L, ParticipantStatus.APPROVED);
        when(activityRepository.findById(10L)).thenReturn(Optional.of(activity));
        when(participantRepository.findByActivityIdAndUserId(10L, 2L)).thenReturn(Optional.of(participant));

        assertThatThrownBy(() -> activityService.join(10L, 2L))
                .isInstanceOf(BizException.class)
                .hasMessage("你已加入或操作过该活动");
    }
}

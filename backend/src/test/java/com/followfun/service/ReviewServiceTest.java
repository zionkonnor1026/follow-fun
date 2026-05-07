package com.followfun.service;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.when;

import com.followfun.TestFixtures;
import com.followfun.api.dto.ReviewDtos.CreateReviewRequest;
import com.followfun.api.dto.ReviewDtos.ReviewResponse;
import com.followfun.common.BizException;
import com.followfun.domain.entity.ReviewEntity;
import com.followfun.domain.enums.ParticipantStatus;
import com.followfun.domain.enums.ReviewType;
import com.followfun.repository.ActivityParticipantRepository;
import com.followfun.repository.ActivityRepository;
import com.followfun.repository.ReviewRepository;
import java.util.Optional;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

@ExtendWith(MockitoExtension.class)
class ReviewServiceTest {

    @Mock
    private ReviewRepository reviewRepository;

    @Mock
    private ActivityRepository activityRepository;

    @Mock
    private ActivityParticipantRepository participantRepository;

    private ReviewService reviewService;

    @BeforeEach
    void setUp() {
        reviewService = new ReviewService(reviewRepository, activityRepository, participantRepository);
    }

    @Test
    void createShouldRejectReviewerWhoIsNotActivityMember() {
        when(activityRepository.findById(10L)).thenReturn(Optional.of(TestFixtures.activity(10L, 1L)));
        when(participantRepository.findByActivityIdAndUserId(10L, 2L)).thenReturn(Optional.empty());

        assertThatThrownBy(() -> reviewService.create(
                10L,
                new CreateReviewRequest(2L, null, 5, "不错", ReviewType.ACTIVITY)
        ))
                .isInstanceOf(BizException.class)
                .hasMessage("只有活动成员可以评价");
    }

    @Test
    void createShouldPersistActivityReview() {
        when(activityRepository.findById(10L)).thenReturn(Optional.of(TestFixtures.activity(10L, 1L)));
        when(participantRepository.findByActivityIdAndUserId(10L, 2L))
                .thenReturn(Optional.of(TestFixtures.participant(1L, 10L, 2L, ParticipantStatus.APPROVED)));
        when(reviewRepository.save(any(ReviewEntity.class))).thenAnswer(invocation -> {
            ReviewEntity review = invocation.getArgument(0);
            review.setId(100L);
            review.prePersist();
            return review;
        });

        ReviewResponse response = reviewService.create(
                10L,
                new CreateReviewRequest(2L, null, 5, "不错", ReviewType.ACTIVITY)
        );

        assertThat(response.id()).isEqualTo(100L);
        assertThat(response.rating()).isEqualTo(5);
        assertThat(response.reviewType()).isEqualTo(ReviewType.ACTIVITY);
    }
}

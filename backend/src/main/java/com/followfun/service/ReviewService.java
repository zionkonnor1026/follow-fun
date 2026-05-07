package com.followfun.service;

import com.followfun.api.dto.ReviewDtos.CreateReviewRequest;
import com.followfun.api.dto.ReviewDtos.ReviewResponse;
import com.followfun.common.BizException;
import com.followfun.common.ErrorCode;
import com.followfun.domain.entity.ReviewEntity;
import com.followfun.domain.enums.ReviewType;
import com.followfun.repository.ActivityParticipantRepository;
import com.followfun.repository.ActivityRepository;
import com.followfun.repository.ReviewRepository;
import java.util.List;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class ReviewService {

    private final ReviewRepository reviewRepository;
    private final ActivityRepository activityRepository;
    private final ActivityParticipantRepository participantRepository;

    public ReviewService(
            ReviewRepository reviewRepository,
            ActivityRepository activityRepository,
            ActivityParticipantRepository participantRepository
    ) {
        this.reviewRepository = reviewRepository;
        this.activityRepository = activityRepository;
        this.participantRepository = participantRepository;
    }

    @Transactional
    public ReviewResponse create(Long activityId, CreateReviewRequest request) {
        activityRepository.findById(activityId)
                .orElseThrow(() -> new BizException(ErrorCode.NOT_FOUND, "活动不存在"));
        participantRepository.findByActivityIdAndUserId(activityId, request.reviewerId())
                .orElseThrow(() -> new BizException(ErrorCode.FORBIDDEN, "只有活动成员可以评价"));
        int rating = request.rating() == null ? 5 : request.rating();
        if (rating < 1 || rating > 5) {
            throw new BizException(ErrorCode.BAD_REQUEST, "评分必须在1到5之间");
        }
        ReviewEntity review = new ReviewEntity();
        review.setActivityId(activityId);
        review.setReviewerId(request.reviewerId());
        review.setTargetUserId(request.targetUserId());
        review.setRating(rating);
        review.setContent(request.content());
        review.setReviewType(request.reviewType() == null ? ReviewType.ACTIVITY : request.reviewType());
        return toResponse(reviewRepository.save(review));
    }

    public List<ReviewResponse> list(Long activityId) {
        return reviewRepository.findByActivityIdOrderByCreatedAtDesc(activityId).stream()
                .map(this::toResponse)
                .toList();
    }

    private ReviewResponse toResponse(ReviewEntity review) {
        return new ReviewResponse(
                review.getId(),
                review.getActivityId(),
                review.getReviewerId(),
                review.getTargetUserId(),
                review.getRating(),
                review.getContent(),
                review.getReviewType(),
                review.getCreatedAt().toString()
        );
    }
}

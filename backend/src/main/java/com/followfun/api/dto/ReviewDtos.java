package com.followfun.api.dto;

import com.followfun.domain.enums.ReviewType;

public final class ReviewDtos {

    private ReviewDtos() {
    }

    public record CreateReviewRequest(Long reviewerId, Long targetUserId, Integer rating, String content, ReviewType reviewType) {
    }

    public record ReviewResponse(
            Long id,
            Long activityId,
            Long reviewerId,
            Long targetUserId,
            Integer rating,
            String content,
            ReviewType reviewType,
            String createdAt
    ) {
    }
}

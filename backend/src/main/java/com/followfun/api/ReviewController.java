package com.followfun.api;

import com.followfun.api.dto.ReviewDtos.CreateReviewRequest;
import com.followfun.api.dto.ReviewDtos.ReviewResponse;
import com.followfun.common.ApiResponse;
import com.followfun.service.ReviewService;
import java.util.List;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/activities/{activityId}/reviews")
public class ReviewController {

    private final ReviewService reviewService;

    public ReviewController(ReviewService reviewService) {
        this.reviewService = reviewService;
    }

    @PostMapping
    public ApiResponse<ReviewResponse> create(
            @PathVariable Long activityId,
            @RequestBody CreateReviewRequest request
    ) {
        return ApiResponse.ok(reviewService.create(activityId, request));
    }

    @GetMapping
    public ApiResponse<List<ReviewResponse>> list(@PathVariable Long activityId) {
        return ApiResponse.ok(reviewService.list(activityId));
    }
}

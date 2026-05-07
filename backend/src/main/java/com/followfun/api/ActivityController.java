package com.followfun.api;

import com.followfun.api.dto.ActivityDtos.ActivityCreateRequest;
import com.followfun.api.dto.ActivityDtos.ActivityResponse;
import com.followfun.api.dto.ActivityDtos.ParticipantResponse;
import com.followfun.api.dto.ActivityDtos.QuitPolicyPreviewResponse;
import com.followfun.common.ApiResponse;
import com.followfun.service.ActivityService;
import java.util.List;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.ModelAttribute;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/activities")
public class ActivityController {

    private final ActivityService activityService;

    public ActivityController(ActivityService activityService) {
        this.activityService = activityService;
    }

    @GetMapping
    public ApiResponse<List<ActivityResponse>> list(
            @RequestParam(required = false) Long userId,
            @RequestParam(required = false) String keyword,
            @RequestParam(required = false) String sortBy,
            @RequestParam(required = false) String sortOrder
    ) {
        return ApiResponse.ok(activityService.listActivities(userId, keyword, sortBy, sortOrder));
    }

    @GetMapping("/creator/{creatorId}")
    public ApiResponse<List<ActivityResponse>> listByCreator(@PathVariable Long creatorId) {
        return ApiResponse.ok(activityService.listByCreator(creatorId));
    }

    @GetMapping("/participant/{userId}")
    public ApiResponse<List<ActivityResponse>> listByParticipant(@PathVariable Long userId) {
        return ApiResponse.ok(activityService.listByParticipant(userId));
    }

    @PostMapping
    public ApiResponse<ActivityResponse> create(@ModelAttribute ActivityCreateRequest request) {
        return ApiResponse.ok(activityService.create(request));
    }

    @PostMapping("/{activityId}/join")
    public ApiResponse<Void> join(@PathVariable Long activityId, @RequestParam Long userId) {
        activityService.join(activityId, userId);
        return ApiResponse.ok();
    }

    @PostMapping("/{activityId}/quit")
    public ApiResponse<Void> quit(@PathVariable Long activityId, @RequestParam Long userId) {
        activityService.quit(activityId, userId);
        return ApiResponse.ok();
    }

    @PostMapping("/{activityId}/request-quit")
    public ApiResponse<Void> requestQuit(@PathVariable Long activityId, @RequestParam Long userId) {
        activityService.requestQuit(activityId, userId);
        return ApiResponse.ok();
    }

    @GetMapping("/{activityId}/quit-preview")
    public ApiResponse<QuitPolicyPreviewResponse> quitPreview(@PathVariable Long activityId, @RequestParam Long userId) {
        return ApiResponse.ok(activityService.quitPreview(activityId, userId));
    }

    @PostMapping("/{activityId}/request-quit-with-confirm")
    public ApiResponse<QuitPolicyPreviewResponse> requestQuitWithConfirm(
            @PathVariable Long activityId,
            @RequestParam Long userId,
            @RequestParam boolean confirmed
    ) {
        return ApiResponse.ok(activityService.requestQuitWithConfirm(activityId, userId, confirmed));
    }

    @DeleteMapping("/{activityId}")
    public ApiResponse<Void> delete(@PathVariable Long activityId, @RequestParam Long userId) {
        activityService.delete(activityId, userId);
        return ApiResponse.ok();
    }

    @GetMapping("/{activityId}/participants")
    public ApiResponse<List<ParticipantResponse>> participants(@PathVariable Long activityId) {
        return ApiResponse.ok(activityService.listParticipants(activityId));
    }

    @GetMapping("/{activityId}/approved-participants")
    public ApiResponse<List<ParticipantResponse>> approvedParticipants(@PathVariable Long activityId) {
        return ApiResponse.ok(activityService.listApprovedParticipants(activityId));
    }

    @PostMapping("/{activityId}/approve/{participantId}")
    public ApiResponse<Void> approve(@PathVariable Long activityId, @PathVariable Long participantId) {
        activityService.approveParticipant(activityId, participantId);
        return ApiResponse.ok();
    }

    @PostMapping("/{activityId}/reject/{participantId}")
    public ApiResponse<Void> reject(@PathVariable Long participantId) {
        activityService.rejectParticipant(participantId);
        return ApiResponse.ok();
    }

    @PostMapping("/{activityId}/approve-quit/{participantId}")
    public ApiResponse<Void> approveQuit(@PathVariable Long participantId) {
        activityService.approveQuit(participantId);
        return ApiResponse.ok();
    }

    @PostMapping("/{activityId}/reject-quit/{participantId}")
    public ApiResponse<Void> rejectQuit(@PathVariable Long participantId) {
        activityService.rejectQuit(participantId);
        return ApiResponse.ok();
    }
}

package com.followfun.api;

import com.followfun.api.dto.LocationDtos.ParticipantLocationResponse;
import com.followfun.api.dto.LocationDtos.ShareLocationRequest;
import com.followfun.common.ApiResponse;
import com.followfun.service.LocationService;
import java.util.List;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/activities")
public class LocationController {

    private final LocationService locationService;

    public LocationController(LocationService locationService) {
        this.locationService = locationService;
    }

    @PostMapping("/{activityId}/location/share")
    public ApiResponse<ParticipantLocationResponse> share(
            @PathVariable Long activityId,
            @RequestBody ShareLocationRequest request
    ) {
        return ApiResponse.ok(locationService.shareLocation(activityId, request));
    }

    @GetMapping("/{activityId}/location/participants")
    public ApiResponse<List<ParticipantLocationResponse>> participantLocations(
            @PathVariable Long activityId,
            @RequestParam Long userId
    ) {
        return ApiResponse.ok(locationService.listParticipantLocations(activityId, userId));
    }

    @PostMapping("/{activityId}/checkin/auto")
    public ApiResponse<Void> autoCheckin(@PathVariable Long activityId, @RequestParam Long userId) {
        locationService.autoCheckin(activityId, userId);
        return ApiResponse.ok();
    }
}

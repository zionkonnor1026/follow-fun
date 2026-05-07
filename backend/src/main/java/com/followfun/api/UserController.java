package com.followfun.api;

import com.followfun.api.dto.UserDtos.UpdateUserProfileRequest;
import com.followfun.api.dto.UserDtos.UserProfileResponse;
import com.followfun.common.ApiResponse;
import com.followfun.service.PointsService;
import com.followfun.service.UserService;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/users")
public class UserController {

    private final UserService userService;
    private final PointsService pointsService;

    public UserController(UserService userService, PointsService pointsService) {
        this.userService = userService;
        this.pointsService = pointsService;
    }

    @GetMapping("/profile")
    public ApiResponse<UserProfileResponse> getProfile(@RequestParam Long userId) {
        return ApiResponse.ok(userService.getProfile(userId));
    }

    @PutMapping("/profile")
    public ApiResponse<UserProfileResponse> updateProfile(@RequestBody UpdateUserProfileRequest request) {
        return ApiResponse.ok(userService.updateProfile(request));
    }

    @PostMapping("/sign-in")
    public ApiResponse<Void> signIn(@RequestParam Long userId) {
        pointsService.signIn(userId);
        return ApiResponse.ok();
    }
}

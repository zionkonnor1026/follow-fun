package com.followfun.api;

import com.followfun.common.ApiResponse;
import java.time.LocalDateTime;
import java.util.Map;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
public class ApiHomeController {

    @GetMapping({"", "/"})
    public ApiResponse<Map<String, Object>> home() {
        return ApiResponse.ok(Map.of(
                "name", "FollowFun Backend API",
                "status", "UP",
                "time", LocalDateTime.now().toString(),
                "health", "/api/actuator/health",
                "activities", "/api/activities"
        ));
    }
}

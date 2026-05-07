package com.followfun.api;

import com.followfun.api.dto.AuthDtos.LoginRequest;
import com.followfun.api.dto.AuthDtos.LoginResponse;
import com.followfun.api.dto.AuthDtos.RegisterRequest;
import com.followfun.api.dto.AuthDtos.SmsLoginRequest;
import com.followfun.api.dto.AuthDtos.ThirdPartyLoginRequest;
import com.followfun.common.ApiResponse;
import com.followfun.domain.enums.AuthIdentityType;
import com.followfun.service.AuthService;
import jakarta.validation.Valid;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/auth")
public class AuthController {

    private final AuthService authService;

    public AuthController(AuthService authService) {
        this.authService = authService;
    }

    @PostMapping("/register")
    public ApiResponse<Void> register(@Valid @RequestBody RegisterRequest request) {
        authService.register(request);
        return ApiResponse.ok();
    }

    @PostMapping("/login")
    public ApiResponse<LoginResponse> login(@Valid @RequestBody LoginRequest request) {
        return ApiResponse.ok(authService.login(request));
    }

    @PostMapping("/login/wechat")
    public ApiResponse<LoginResponse> wechatLogin(@RequestBody ThirdPartyLoginRequest request) {
        return ApiResponse.ok(authService.thirdPartyLogin(AuthIdentityType.WECHAT, request));
    }

    @PostMapping("/login/qq")
    public ApiResponse<LoginResponse> qqLogin(@RequestBody ThirdPartyLoginRequest request) {
        return ApiResponse.ok(authService.thirdPartyLogin(AuthIdentityType.QQ, request));
    }

    @PostMapping("/login/sms")
    public ApiResponse<LoginResponse> smsLogin(@Valid @RequestBody SmsLoginRequest request) {
        return ApiResponse.ok(authService.smsLogin(request));
    }
}

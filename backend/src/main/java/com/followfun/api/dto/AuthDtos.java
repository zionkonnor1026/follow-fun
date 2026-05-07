package com.followfun.api.dto;

import jakarta.validation.constraints.NotBlank;

public final class AuthDtos {

    private AuthDtos() {
    }

    public record RegisterRequest(
            @NotBlank String username,
            String email,
            @NotBlank String password,
            String phone
    ) {
    }

    public record LoginRequest(@NotBlank String usernameOrPhone, @NotBlank String password) {
    }

    public record ThirdPartyLoginRequest(String wechatId, String qqId, String username, String phone) {
    }

    public record SmsLoginRequest(@NotBlank String phone, @NotBlank String code) {
    }

    public record LoginResponse(Long userId, String username, String email, String phone, String token) {
    }
}

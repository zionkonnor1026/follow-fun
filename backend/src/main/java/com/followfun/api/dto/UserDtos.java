package com.followfun.api.dto;

public final class UserDtos {

    private UserDtos() {
    }

    public record UpdateUserProfileRequest(
            Long userId,
            String displayName,
            String gender,
            String bio,
            String city,
            String address,
            Boolean realNameVerified,
            String avatar
    ) {
    }

    public record UserProfileResponse(
            Long userId,
            String username,
            String displayName,
            String gender,
            boolean realNameVerified,
            String bio,
            String city,
            String address,
            String avatar,
            String email,
            String phone
    ) {
    }
}

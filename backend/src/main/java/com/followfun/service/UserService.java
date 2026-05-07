package com.followfun.service;

import com.followfun.api.dto.UserDtos.UpdateUserProfileRequest;
import com.followfun.api.dto.UserDtos.UserProfileResponse;
import com.followfun.common.BizException;
import com.followfun.common.ErrorCode;
import com.followfun.domain.entity.UserEntity;
import com.followfun.repository.UserRepository;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.util.StringUtils;

@Service
public class UserService {

    private final UserRepository userRepository;

    public UserService(UserRepository userRepository) {
        this.userRepository = userRepository;
    }

    public UserProfileResponse getProfile(Long userId) {
        UserEntity user = getUser(userId);
        return toResponse(user);
    }

    @Transactional
    public UserProfileResponse updateProfile(UpdateUserProfileRequest request) {
        UserEntity user = getUser(request.userId());
        if (StringUtils.hasText(request.displayName())) {
            user.setDisplayName(request.displayName());
        }
        user.setGender(request.gender());
        user.setBio(request.bio());
        user.setCity(request.city());
        user.setAddress(request.address());
        if (request.realNameVerified() != null) {
            user.setRealNameVerified(request.realNameVerified());
        }
        if (StringUtils.hasText(request.avatar())) {
            user.setAvatarUrl(request.avatar());
        }
        return toResponse(userRepository.save(user));
    }

    public UserEntity getUser(Long userId) {
        return userRepository.findById(userId)
                .orElseThrow(() -> new BizException(ErrorCode.NOT_FOUND, "用户不存在"));
    }

    public UserProfileResponse toResponse(UserEntity user) {
        return new UserProfileResponse(
                user.getId(),
                user.getUsername(),
                user.getDisplayName(),
                user.getGender(),
                Boolean.TRUE.equals(user.getRealNameVerified()),
                user.getBio(),
                user.getCity(),
                user.getAddress(),
                user.getAvatarUrl(),
                user.getEmail(),
                user.getPhone()
        );
    }
}

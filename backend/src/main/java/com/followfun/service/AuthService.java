package com.followfun.service;

import com.followfun.api.dto.AuthDtos.LoginRequest;
import com.followfun.api.dto.AuthDtos.LoginResponse;
import com.followfun.api.dto.AuthDtos.RegisterRequest;
import com.followfun.api.dto.AuthDtos.SmsLoginRequest;
import com.followfun.api.dto.AuthDtos.ThirdPartyLoginRequest;
import com.followfun.common.BizException;
import com.followfun.common.ErrorCode;
import com.followfun.config.AppProperties;
import com.followfun.domain.entity.UserAuthIdentityEntity;
import com.followfun.domain.entity.UserEntity;
import com.followfun.domain.enums.AuthIdentityType;
import com.followfun.repository.UserAuthIdentityRepository;
import com.followfun.repository.UserRepository;
import com.followfun.security.JwtService;
import java.util.Locale;
import java.util.Optional;
import org.springframework.data.redis.core.StringRedisTemplate;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.util.StringUtils;

@Service
public class AuthService {

    private final AppProperties appProperties;
    private final UserRepository userRepository;
    private final UserAuthIdentityRepository identityRepository;
    private final PasswordEncoder passwordEncoder;
    private final JwtService jwtService;
    private final PointsService pointsService;
    private final StringRedisTemplate redisTemplate;

    public AuthService(
            AppProperties appProperties,
            UserRepository userRepository,
            UserAuthIdentityRepository identityRepository,
            PasswordEncoder passwordEncoder,
            JwtService jwtService,
            PointsService pointsService,
            StringRedisTemplate redisTemplate
    ) {
        this.appProperties = appProperties;
        this.userRepository = userRepository;
        this.identityRepository = identityRepository;
        this.passwordEncoder = passwordEncoder;
        this.jwtService = jwtService;
        this.pointsService = pointsService;
        this.redisTemplate = redisTemplate;
    }

    @Transactional
    public void register(RegisterRequest request) {
        String username = normalizeUsername(request.username());
        if (userRepository.existsByUsername(username)) {
            throw new BizException(ErrorCode.CONFLICT, "用户名已存在");
        }
        if (StringUtils.hasText(request.phone()) && userRepository.existsByPhone(request.phone())) {
            throw new BizException(ErrorCode.CONFLICT, "手机号已存在");
        }

        UserEntity user = new UserEntity();
        user.setUsername(username);
        user.setDisplayName(username);
        user.setEmail(request.email());
        user.setPhone(request.phone());
        user.setPasswordHash(passwordEncoder.encode(request.password()));
        userRepository.save(user);
        bindMobileIfNecessary(user.getId(), request.phone());
        pointsService.initializeAccount(user.getId());
    }

    public LoginResponse login(LoginRequest request) {
        UserEntity user = userRepository.findByPhone(request.usernameOrPhone())
                .or(() -> userRepository.findByUsername(request.usernameOrPhone()))
                .orElseThrow(() -> new BizException(ErrorCode.UNAUTHORIZED, "账号或密码错误"));
        if (!StringUtils.hasText(user.getPasswordHash())
                || !passwordEncoder.matches(request.password(), user.getPasswordHash())) {
            throw new BizException(ErrorCode.UNAUTHORIZED, "账号或密码错误");
        }
        return toLoginResponse(user);
    }

    @Transactional
    public LoginResponse smsLogin(SmsLoginRequest request) {
        String cacheKey = "sms:login:" + request.phone();
        boolean validByDevCode = appProperties.security().devSmsCode().equals(request.code());
        String cachedCode = validByDevCode ? null : redisTemplate.opsForValue().get(cacheKey);
        boolean validByRedis = StringUtils.hasText(cachedCode) && cachedCode.equals(request.code());
        if (!validByRedis && !validByDevCode) {
            throw new BizException(ErrorCode.UNAUTHORIZED, "验证码错误");
        }
        UserEntity user = userRepository.findByPhone(request.phone())
                .orElseGet(() -> createMobileUser(request.phone()));
        return toLoginResponse(user);
    }

    @Transactional
    public LoginResponse thirdPartyLogin(AuthIdentityType type, ThirdPartyLoginRequest request) {
        String identifier = switch (type) {
            case WECHAT -> request.wechatId();
            case QQ -> request.qqId();
            case MOBILE -> request.phone();
        };
        if (!StringUtils.hasText(identifier)) {
            throw new BizException(ErrorCode.BAD_REQUEST, "第三方登录标识不能为空");
        }

        Optional<UserAuthIdentityEntity> identity =
                identityRepository.findByIdentityTypeAndIdentifier(type, identifier);
        if (identity.isPresent()) {
            UserEntity user = getUser(identity.get().getUserId());
            return toLoginResponse(user);
        }

        UserEntity user = resolveOrCreateThirdPartyUser(type, identifier, request.username(), request.phone());
        UserAuthIdentityEntity newIdentity = new UserAuthIdentityEntity();
        newIdentity.setUserId(user.getId());
        newIdentity.setIdentityType(type);
        newIdentity.setIdentifier(identifier);
        identityRepository.save(newIdentity);
        return toLoginResponse(user);
    }

    private UserEntity resolveOrCreateThirdPartyUser(
            AuthIdentityType type,
            String identifier,
            String username,
            String phone
    ) {
        if (StringUtils.hasText(phone)) {
            Optional<UserEntity> existsByPhone = userRepository.findByPhone(phone);
            if (existsByPhone.isPresent()) {
                return existsByPhone.get();
            }
        }

        String baseUsername = StringUtils.hasText(username)
                ? normalizeUsername(username)
                : type.name().toLowerCase(Locale.ROOT) + "_" + identifier.replaceAll("[^A-Za-z0-9]", "");
        String finalUsername = uniqueUsername(baseUsername);

        UserEntity user = new UserEntity();
        user.setUsername(finalUsername);
        user.setDisplayName(StringUtils.hasText(username) ? username : finalUsername);
        user.setPhone(phone);
        userRepository.save(user);
        bindMobileIfNecessary(user.getId(), phone);
        pointsService.initializeAccount(user.getId());
        return user;
    }

    private UserEntity createMobileUser(String phone) {
        UserEntity user = new UserEntity();
        String username = uniqueUsername("u" + phone);
        user.setUsername(username);
        user.setDisplayName(username);
        user.setPhone(phone);
        userRepository.save(user);
        bindMobileIfNecessary(user.getId(), phone);
        pointsService.initializeAccount(user.getId());
        return user;
    }

    private void bindMobileIfNecessary(Long userId, String phone) {
        if (!StringUtils.hasText(phone)) {
            return;
        }
        identityRepository.findByIdentityTypeAndIdentifier(AuthIdentityType.MOBILE, phone)
                .orElseGet(() -> {
                    UserAuthIdentityEntity identity = new UserAuthIdentityEntity();
                    identity.setUserId(userId);
                    identity.setIdentityType(AuthIdentityType.MOBILE);
                    identity.setIdentifier(phone);
                    return identityRepository.save(identity);
                });
    }

    private UserEntity getUser(Long userId) {
        return userRepository.findById(userId)
                .orElseThrow(() -> new BizException(ErrorCode.NOT_FOUND, "用户不存在"));
    }

    private LoginResponse toLoginResponse(UserEntity user) {
        String token = jwtService.issueToken(user.getId(), user.getUsername());
        return new LoginResponse(user.getId(), user.getUsername(), user.getEmail(), user.getPhone(), token);
    }

    private String normalizeUsername(String username) {
        return username.trim();
    }

    private String uniqueUsername(String baseUsername) {
        String candidate = baseUsername;
        int suffix = 1;
        while (userRepository.existsByUsername(candidate)) {
            candidate = baseUsername + "_" + suffix;
            suffix++;
        }
        return candidate;
    }
}

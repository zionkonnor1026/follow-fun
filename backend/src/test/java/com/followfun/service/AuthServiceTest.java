package com.followfun.service;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import com.followfun.TestFixtures;
import com.followfun.api.dto.AuthDtos.LoginRequest;
import com.followfun.api.dto.AuthDtos.LoginResponse;
import com.followfun.api.dto.AuthDtos.RegisterRequest;
import com.followfun.api.dto.AuthDtos.SmsLoginRequest;
import com.followfun.common.BizException;
import com.followfun.domain.entity.UserEntity;
import com.followfun.repository.UserAuthIdentityRepository;
import com.followfun.repository.UserRepository;
import com.followfun.security.JwtService;
import java.util.Optional;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.data.redis.core.StringRedisTemplate;
import org.springframework.security.crypto.bcrypt.BCryptPasswordEncoder;
import org.springframework.security.crypto.password.PasswordEncoder;

@ExtendWith(MockitoExtension.class)
class AuthServiceTest {

    @Mock
    private UserRepository userRepository;

    @Mock
    private UserAuthIdentityRepository identityRepository;

    @Mock
    private PointsService pointsService;

    @Mock
    private StringRedisTemplate redisTemplate;

    private PasswordEncoder passwordEncoder;
    private AuthService authService;

    @BeforeEach
    void setUp() {
        passwordEncoder = new BCryptPasswordEncoder();
        JwtService jwtService = new JwtService(TestFixtures.appProperties());
        authService = new AuthService(
                TestFixtures.appProperties(),
                userRepository,
                identityRepository,
                passwordEncoder,
                jwtService,
                pointsService,
                redisTemplate
        );
    }

    @Test
    void registerShouldCreateUserBindMobileAndInitializePoints() {
        when(userRepository.existsByUsername("alice")).thenReturn(false);
        when(userRepository.existsByPhone("13800000001")).thenReturn(false);
        when(userRepository.save(any(UserEntity.class))).thenAnswer(invocation -> {
            UserEntity user = invocation.getArgument(0);
            user.setId(1L);
            return user;
        });

        authService.register(new RegisterRequest("alice", "alice@example.com", "password123", "13800000001"));

        verify(userRepository).save(any(UserEntity.class));
        verify(identityRepository).save(any());
        verify(pointsService).initializeAccount(1L);
    }

    @Test
    void loginShouldIssueTokenWhenPasswordMatches() {
        UserEntity user = TestFixtures.user(1L);
        user.setPasswordHash(passwordEncoder.encode("password123"));
        when(userRepository.findByPhone("alice")).thenReturn(Optional.empty());
        when(userRepository.findByUsername("alice")).thenReturn(Optional.of(user));

        LoginResponse response = authService.login(new LoginRequest("alice", "password123"));

        assertThat(response.userId()).isEqualTo(1L);
        assertThat(response.token()).isNotBlank();
    }

    @Test
    void loginShouldRejectWrongPassword() {
        UserEntity user = TestFixtures.user(1L);
        user.setPasswordHash(passwordEncoder.encode("right-password"));
        when(userRepository.findByPhone("alice")).thenReturn(Optional.empty());
        when(userRepository.findByUsername("alice")).thenReturn(Optional.of(user));

        assertThatThrownBy(() -> authService.login(new LoginRequest("alice", "wrong-password")))
                .isInstanceOf(BizException.class)
                .hasMessage("账号或密码错误");
    }

    @Test
    void smsLoginShouldCreateUserWithDevCode() {
        when(userRepository.findByPhone("13800000002")).thenReturn(Optional.empty());
        when(userRepository.existsByUsername("u13800000002")).thenReturn(false);
        when(userRepository.save(any(UserEntity.class))).thenAnswer(invocation -> {
            UserEntity user = invocation.getArgument(0);
            user.setId(2L);
            return user;
        });

        LoginResponse response = authService.smsLogin(new SmsLoginRequest("13800000002", "123456"));

        assertThat(response.userId()).isEqualTo(2L);
        assertThat(response.token()).isNotBlank();
        verify(pointsService).initializeAccount(2L);
    }
}

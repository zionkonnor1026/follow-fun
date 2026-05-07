package com.followfun.service;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import com.followfun.TestFixtures;
import com.followfun.common.BizException;
import com.followfun.domain.entity.PointsAccountEntity;
import com.followfun.domain.entity.PointsFreezeEntity;
import com.followfun.domain.entity.PointsLedgerEntity;
import com.followfun.domain.enums.PointsFreezeStatus;
import com.followfun.repository.PointsAccountRepository;
import com.followfun.repository.PointsFreezeRepository;
import com.followfun.repository.PointsLedgerRepository;
import java.util.Optional;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.ArgumentCaptor;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

@ExtendWith(MockitoExtension.class)
class PointsServiceTest {

    @Mock
    private PointsAccountRepository accountRepository;

    @Mock
    private PointsLedgerRepository ledgerRepository;

    @Mock
    private PointsFreezeRepository freezeRepository;

    private PointsService pointsService;

    @BeforeEach
    void setUp() {
        pointsService = new PointsService(TestFixtures.appProperties(), accountRepository, ledgerRepository, freezeRepository);
    }

    @Test
    void initializeAccountShouldGrantInitialPointsAndWriteLedger() {
        when(accountRepository.findByUserId(1L)).thenReturn(Optional.empty());

        pointsService.initializeAccount(1L);

        ArgumentCaptor<PointsAccountEntity> accountCaptor = ArgumentCaptor.forClass(PointsAccountEntity.class);
        ArgumentCaptor<PointsLedgerEntity> ledgerCaptor = ArgumentCaptor.forClass(PointsLedgerEntity.class);
        verify(accountRepository).save(accountCaptor.capture());
        verify(ledgerRepository).save(ledgerCaptor.capture());
        assertThat(accountCaptor.getValue().getAvailablePoints()).isEqualTo(100);
        assertThat(accountCaptor.getValue().getFrozenPoints()).isZero();
        assertThat(ledgerCaptor.getValue().getAmount()).isEqualTo(100);
        assertThat(ledgerCaptor.getValue().getIdempotencyKey()).isEqualTo("initial:1");
    }

    @Test
    void freezeForActivityShouldMoveAvailablePointsToFrozenPoints() {
        PointsAccountEntity account = TestFixtures.pointsAccount(1L, 100, 0);
        when(freezeRepository.findByUserIdAndActivityId(1L, 10L)).thenReturn(Optional.empty());
        when(accountRepository.findByUserIdForUpdate(1L)).thenReturn(Optional.of(account));

        pointsService.freezeForActivity(1L, 10L, 30);

        ArgumentCaptor<PointsFreezeEntity> freezeCaptor = ArgumentCaptor.forClass(PointsFreezeEntity.class);
        ArgumentCaptor<PointsLedgerEntity> ledgerCaptor = ArgumentCaptor.forClass(PointsLedgerEntity.class);
        verify(freezeRepository).save(freezeCaptor.capture());
        verify(ledgerRepository).save(ledgerCaptor.capture());
        assertThat(account.getAvailablePoints()).isEqualTo(70);
        assertThat(account.getFrozenPoints()).isEqualTo(30);
        assertThat(freezeCaptor.getValue().getStatus()).isEqualTo(PointsFreezeStatus.FROZEN);
        assertThat(ledgerCaptor.getValue().getAmount()).isEqualTo(-30);
    }

    @Test
    void freezeForActivityShouldRejectWhenPointsAreNotEnough() {
        PointsAccountEntity account = TestFixtures.pointsAccount(1L, 10, 0);
        when(freezeRepository.findByUserIdAndActivityId(1L, 10L)).thenReturn(Optional.empty());
        when(accountRepository.findByUserIdForUpdate(1L)).thenReturn(Optional.of(account));

        assertThatThrownBy(() -> pointsService.freezeForActivity(1L, 10L, 30))
                .isInstanceOf(BizException.class)
                .hasMessage("可用积分不足");

        verify(freezeRepository, never()).save(any());
        verify(ledgerRepository, never()).save(any());
    }

    @Test
    void releaseForActivityShouldUnfreezePointsOnlyOnce() {
        PointsFreezeEntity freeze = TestFixtures.pointsFreeze(1L, 10L, 30, PointsFreezeStatus.FROZEN);
        PointsAccountEntity account = TestFixtures.pointsAccount(1L, 70, 30);
        when(freezeRepository.findByUserIdAndActivityId(1L, 10L)).thenReturn(Optional.of(freeze));
        when(accountRepository.findByUserIdForUpdate(1L)).thenReturn(Optional.of(account));
        when(ledgerRepository.existsByIdempotencyKey("activity-release:10:1")).thenReturn(false);

        pointsService.releaseForActivity(1L, 10L);

        assertThat(account.getAvailablePoints()).isEqualTo(100);
        assertThat(account.getFrozenPoints()).isZero();
        assertThat(freeze.getStatus()).isEqualTo(PointsFreezeStatus.RELEASED);
        verify(ledgerRepository).save(any(PointsLedgerEntity.class));
    }
}

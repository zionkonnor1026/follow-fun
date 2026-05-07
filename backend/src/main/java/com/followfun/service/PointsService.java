package com.followfun.service;

import com.followfun.common.BizException;
import com.followfun.common.ErrorCode;
import com.followfun.config.AppProperties;
import com.followfun.domain.entity.PointsAccountEntity;
import com.followfun.domain.entity.PointsFreezeEntity;
import com.followfun.domain.entity.PointsLedgerEntity;
import com.followfun.domain.enums.PointsChangeType;
import com.followfun.domain.enums.PointsFreezeStatus;
import com.followfun.repository.PointsAccountRepository;
import com.followfun.repository.PointsFreezeRepository;
import com.followfun.repository.PointsLedgerRepository;
import java.time.LocalDate;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class PointsService {

    private final AppProperties appProperties;
    private final PointsAccountRepository accountRepository;
    private final PointsLedgerRepository ledgerRepository;
    private final PointsFreezeRepository freezeRepository;

    public PointsService(
            AppProperties appProperties,
            PointsAccountRepository accountRepository,
            PointsLedgerRepository ledgerRepository,
            PointsFreezeRepository freezeRepository
    ) {
        this.appProperties = appProperties;
        this.accountRepository = accountRepository;
        this.ledgerRepository = ledgerRepository;
        this.freezeRepository = freezeRepository;
    }

    @Transactional
    public void initializeAccount(Long userId) {
        if (accountRepository.findByUserId(userId).isPresent()) {
            return;
        }
        PointsAccountEntity account = new PointsAccountEntity();
        account.setUserId(userId);
        account.setAvailablePoints(appProperties.points().initialPoints());
        account.setFrozenPoints(0);
        account.setTotalEarnedPoints(appProperties.points().initialPoints());
        account.setTotalPenaltyPoints(0);
        accountRepository.save(account);

        writeLedger(account, PointsChangeType.INITIAL_GRANT, appProperties.points().initialPoints(),
                0, account.getAvailablePoints(), 0, 0, "USER", String.valueOf(userId),
                "initial:" + userId, "新用户初始积分");
    }

    @Transactional
    public void signIn(Long userId) {
        String idempotencyKey = "signin:" + userId + ":" + LocalDate.now();
        if (ledgerRepository.existsByIdempotencyKey(idempotencyKey)) {
            return;
        }
        PointsAccountEntity account = accountRepository.findByUserIdForUpdate(userId)
                .orElseThrow(() -> new BizException(ErrorCode.NOT_FOUND, "积分账户不存在"));
        int beforeAvailable = account.getAvailablePoints();
        int beforeFrozen = account.getFrozenPoints();
        int amount = appProperties.points().dailySignInPoints();
        account.setAvailablePoints(beforeAvailable + amount);
        account.setTotalEarnedPoints(account.getTotalEarnedPoints() + amount);
        accountRepository.save(account);
        writeLedger(account, PointsChangeType.SIGN_IN, amount, beforeAvailable, account.getAvailablePoints(),
                beforeFrozen, account.getFrozenPoints(), "SIGN_IN", LocalDate.now().toString(),
                idempotencyKey, "每日签到");
    }

    @Transactional
    public void freezeForActivity(Long userId, Long activityId, int amount) {
        if (amount <= 0) {
            return;
        }
        String idempotencyKey = "activity-freeze:" + activityId + ":" + userId;
        if (freezeRepository.findByUserIdAndActivityId(userId, activityId).isPresent()) {
            return;
        }
        PointsAccountEntity account = accountRepository.findByUserIdForUpdate(userId)
                .orElseThrow(() -> new BizException(ErrorCode.NOT_FOUND, "积分账户不存在"));
        if (account.getAvailablePoints() < amount) {
            throw new BizException(ErrorCode.POINTS_NOT_ENOUGH, "可用积分不足");
        }
        int beforeAvailable = account.getAvailablePoints();
        int beforeFrozen = account.getFrozenPoints();
        account.setAvailablePoints(beforeAvailable - amount);
        account.setFrozenPoints(beforeFrozen + amount);
        accountRepository.save(account);

        PointsFreezeEntity freeze = new PointsFreezeEntity();
        freeze.setUserId(userId);
        freeze.setActivityId(activityId);
        freeze.setAmount(amount);
        freeze.setStatus(PointsFreezeStatus.FROZEN);
        freeze.setIdempotencyKey(idempotencyKey);
        freezeRepository.save(freeze);

        writeLedger(account, PointsChangeType.ACTIVITY_FREEZE, -amount, beforeAvailable,
                account.getAvailablePoints(), beforeFrozen, account.getFrozenPoints(),
                "ACTIVITY", String.valueOf(activityId), idempotencyKey, "报名活动冻结积分");
    }

    @Transactional
    public void releaseForActivity(Long userId, Long activityId) {
        PointsFreezeEntity freeze = freezeRepository.findByUserIdAndActivityId(userId, activityId)
                .orElse(null);
        if (freeze == null || freeze.getStatus() != PointsFreezeStatus.FROZEN) {
            return;
        }
        PointsAccountEntity account = accountRepository.findByUserIdForUpdate(userId)
                .orElseThrow(() -> new BizException(ErrorCode.NOT_FOUND, "积分账户不存在"));
        int amount = freeze.getAmount();
        int beforeAvailable = account.getAvailablePoints();
        int beforeFrozen = account.getFrozenPoints();
        account.setAvailablePoints(beforeAvailable + amount);
        account.setFrozenPoints(Math.max(0, beforeFrozen - amount));
        accountRepository.save(account);

        freeze.setStatus(PointsFreezeStatus.RELEASED);
        freezeRepository.save(freeze);

        String idempotencyKey = "activity-release:" + activityId + ":" + userId;
        if (!ledgerRepository.existsByIdempotencyKey(idempotencyKey)) {
            writeLedger(account, PointsChangeType.ACTIVITY_UNFREEZE, amount, beforeAvailable,
                    account.getAvailablePoints(), beforeFrozen, account.getFrozenPoints(),
                    "ACTIVITY", String.valueOf(activityId), idempotencyKey, "到场返还冻结积分");
        }
    }

    @Transactional
    public void penalizeForActivity(Long userId, Long activityId) {
        PointsFreezeEntity freeze = freezeRepository.findByUserIdAndActivityId(userId, activityId)
                .orElse(null);
        if (freeze == null || freeze.getStatus() != PointsFreezeStatus.FROZEN) {
            return;
        }
        PointsAccountEntity account = accountRepository.findByUserIdForUpdate(userId)
                .orElseThrow(() -> new BizException(ErrorCode.NOT_FOUND, "积分账户不存在"));
        int amount = freeze.getAmount();
        int beforeAvailable = account.getAvailablePoints();
        int beforeFrozen = account.getFrozenPoints();
        account.setFrozenPoints(Math.max(0, beforeFrozen - amount));
        account.setTotalPenaltyPoints(account.getTotalPenaltyPoints() + amount);
        accountRepository.save(account);

        freeze.setStatus(PointsFreezeStatus.PENALIZED);
        freezeRepository.save(freeze);

        String idempotencyKey = "activity-penalty:" + activityId + ":" + userId;
        if (!ledgerRepository.existsByIdempotencyKey(idempotencyKey)) {
            writeLedger(account, PointsChangeType.ACTIVITY_PENALTY, -amount, beforeAvailable,
                    account.getAvailablePoints(), beforeFrozen, account.getFrozenPoints(),
                    "ACTIVITY", String.valueOf(activityId), idempotencyKey, "未到/迟到扣罚冻结积分");
        }
    }

    private void writeLedger(
            PointsAccountEntity account,
            PointsChangeType changeType,
            int amount,
            int availableBefore,
            int availableAfter,
            int frozenBefore,
            int frozenAfter,
            String bizType,
            String bizId,
            String idempotencyKey,
            String remark
    ) {
        PointsLedgerEntity ledger = new PointsLedgerEntity();
        ledger.setUserId(account.getUserId());
        ledger.setChangeType(changeType);
        ledger.setAmount(amount);
        ledger.setAvailableBefore(availableBefore);
        ledger.setAvailableAfter(availableAfter);
        ledger.setFrozenBefore(frozenBefore);
        ledger.setFrozenAfter(frozenAfter);
        ledger.setBizType(bizType);
        ledger.setBizId(bizId);
        ledger.setIdempotencyKey(idempotencyKey);
        ledger.setRemark(remark);
        ledgerRepository.save(ledger);
    }
}

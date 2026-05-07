package com.followfun.repository;

import com.followfun.domain.entity.PointsLedgerEntity;
import org.springframework.data.jpa.repository.JpaRepository;

public interface PointsLedgerRepository extends JpaRepository<PointsLedgerEntity, Long> {

    boolean existsByIdempotencyKey(String idempotencyKey);
}

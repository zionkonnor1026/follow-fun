package com.followfun.repository;

import com.followfun.domain.entity.PointsAccountEntity;
import jakarta.persistence.LockModeType;
import java.util.Optional;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Lock;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

public interface PointsAccountRepository extends JpaRepository<PointsAccountEntity, Long> {

    Optional<PointsAccountEntity> findByUserId(Long userId);

    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("select a from PointsAccountEntity a where a.userId = :userId")
    Optional<PointsAccountEntity> findByUserIdForUpdate(@Param("userId") Long userId);
}

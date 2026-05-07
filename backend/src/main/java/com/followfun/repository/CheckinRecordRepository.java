package com.followfun.repository;

import com.followfun.domain.entity.CheckinRecordEntity;
import org.springframework.data.jpa.repository.JpaRepository;

public interface CheckinRecordRepository extends JpaRepository<CheckinRecordEntity, Long> {
}

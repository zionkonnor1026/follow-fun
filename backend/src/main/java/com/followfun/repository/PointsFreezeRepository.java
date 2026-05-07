package com.followfun.repository;

import com.followfun.domain.entity.PointsFreezeEntity;
import java.util.Optional;
import org.springframework.data.jpa.repository.JpaRepository;

public interface PointsFreezeRepository extends JpaRepository<PointsFreezeEntity, Long> {

    Optional<PointsFreezeEntity> findByUserIdAndActivityId(Long userId, Long activityId);
}

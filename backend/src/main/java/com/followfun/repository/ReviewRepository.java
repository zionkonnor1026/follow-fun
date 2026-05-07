package com.followfun.repository;

import com.followfun.domain.entity.ReviewEntity;
import java.util.List;
import org.springframework.data.jpa.repository.JpaRepository;

public interface ReviewRepository extends JpaRepository<ReviewEntity, Long> {

    List<ReviewEntity> findByActivityIdOrderByCreatedAtDesc(Long activityId);
}

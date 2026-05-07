package com.followfun.repository;

import com.followfun.domain.entity.ActivityParticipantEntity;
import com.followfun.domain.enums.ParticipantStatus;
import java.util.Collection;
import java.util.List;
import java.util.Optional;
import org.springframework.data.jpa.repository.JpaRepository;

public interface ActivityParticipantRepository extends JpaRepository<ActivityParticipantEntity, Long> {

    Optional<ActivityParticipantEntity> findByActivityIdAndUserId(Long activityId, Long userId);

    List<ActivityParticipantEntity> findByActivityIdOrderByCreatedAtAsc(Long activityId);

    List<ActivityParticipantEntity> findByUserIdOrderByCreatedAtDesc(Long userId);

    long countByActivityIdAndStatusIn(Long activityId, Collection<ParticipantStatus> statuses);

    long countByActivityIdAndStatus(Long activityId, ParticipantStatus status);

    long countByActivityIdAndQuitRequestedTrue(Long activityId);
}

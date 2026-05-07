package com.followfun.repository;

import com.followfun.domain.entity.ActivityEntity;
import com.followfun.domain.enums.ActivityStatus;
import java.util.Collection;
import java.util.List;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

public interface ActivityRepository extends JpaRepository<ActivityEntity, Long> {

    List<ActivityEntity> findByCreatorIdOrderByActivityDateDesc(Long creatorId);

    List<ActivityEntity> findByStatusInOrderByActivityDateAsc(Collection<ActivityStatus> statuses);

    @Query("""
            select a from ActivityEntity a
            where lower(a.name) like lower(concat('%', :keyword, '%'))
               or lower(coalesce(a.description, '')) like lower(concat('%', :keyword, '%'))
            order by a.activityDate asc
            """)
    List<ActivityEntity> search(@Param("keyword") String keyword);
}

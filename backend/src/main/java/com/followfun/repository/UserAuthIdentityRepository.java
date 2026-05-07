package com.followfun.repository;

import com.followfun.domain.entity.UserAuthIdentityEntity;
import com.followfun.domain.enums.AuthIdentityType;
import java.util.Optional;
import org.springframework.data.jpa.repository.JpaRepository;

public interface UserAuthIdentityRepository extends JpaRepository<UserAuthIdentityEntity, Long> {

    Optional<UserAuthIdentityEntity> findByIdentityTypeAndIdentifier(AuthIdentityType identityType, String identifier);
}

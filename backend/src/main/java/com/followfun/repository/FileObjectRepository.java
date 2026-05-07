package com.followfun.repository;

import com.followfun.domain.entity.FileObjectEntity;
import org.springframework.data.jpa.repository.JpaRepository;

public interface FileObjectRepository extends JpaRepository<FileObjectEntity, Long> {
}

package com.followfun.chat.repository;

import com.followfun.chat.document.ChatMessageDocument;
import java.util.List;
import java.util.Optional;
import org.springframework.data.mongodb.repository.MongoRepository;

public interface ChatMessageRepository extends MongoRepository<ChatMessageDocument, Long> {

    List<ChatMessageDocument> findTop50ByActivityIdOrderByIdDesc(Long activityId);

    List<ChatMessageDocument> findByActivityIdAndIdGreaterThanOrderByIdAsc(Long activityId, Long id);

    Optional<ChatMessageDocument> findTopByActivityIdOrderByIdDesc(Long activityId);
}

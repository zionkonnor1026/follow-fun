package com.followfun.chat.repository;

import com.followfun.chat.document.ChatRoomDocument;
import java.util.Collection;
import java.util.List;
import org.springframework.data.mongodb.repository.MongoRepository;

public interface ChatRoomRepository extends MongoRepository<ChatRoomDocument, Long> {

    List<ChatRoomDocument> findByActivityIdIn(Collection<Long> activityIds);
}

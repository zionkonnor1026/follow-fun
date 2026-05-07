package com.followfun.chat.repository;

import com.followfun.chat.document.ChatRoomMemberDocument;
import java.util.List;
import java.util.Optional;
import org.springframework.data.mongodb.repository.MongoRepository;

public interface ChatRoomMemberRepository extends MongoRepository<ChatRoomMemberDocument, String> {

    Optional<ChatRoomMemberDocument> findByActivityIdAndUserId(Long activityId, Long userId);

    List<ChatRoomMemberDocument> findByUserIdAndStatus(Long userId, String status);
}

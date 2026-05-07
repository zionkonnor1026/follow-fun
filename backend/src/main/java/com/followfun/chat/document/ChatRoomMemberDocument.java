package com.followfun.chat.document;

import java.time.LocalDateTime;
import lombok.Getter;
import lombok.Setter;
import org.springframework.data.annotation.Id;
import org.springframework.data.mongodb.core.mapping.Document;

@Getter
@Setter
@Document("chat_room_member")
public class ChatRoomMemberDocument {

    @Id
    private String id;

    private Long activityId;

    private Long userId;

    private String username;

    private String avatarUrl;

    private String status;

    private boolean muted;

    private LocalDateTime joinedAt;

    public static String makeId(Long activityId, Long userId) {
        return activityId + ":" + userId;
    }
}

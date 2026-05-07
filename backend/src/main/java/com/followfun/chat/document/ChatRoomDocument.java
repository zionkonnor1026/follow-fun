package com.followfun.chat.document;

import java.time.LocalDateTime;
import lombok.Getter;
import lombok.Setter;
import org.springframework.data.annotation.Id;
import org.springframework.data.mongodb.core.mapping.Document;

@Getter
@Setter
@Document("chat_room")
public class ChatRoomDocument {

    @Id
    private Long activityId;

    private String activityName;

    private Long ownerId;

    private String status;

    private LocalDateTime createdAt;

    private LocalDateTime updatedAt;
}

package com.followfun.chat.document;

import java.time.LocalDateTime;
import lombok.Getter;
import lombok.Setter;
import org.springframework.data.annotation.Id;
import org.springframework.data.mongodb.core.index.Indexed;
import org.springframework.data.mongodb.core.mapping.Document;

@Getter
@Setter
@Document("chat_message")
public class ChatMessageDocument {

    @Id
    private Long id;

    @Indexed
    private Long activityId;

    private Long senderId;

    private String senderName;

    private String content;

    private String messageType;

    private Long mediaFileId;

    private String status;

    @Indexed
    private LocalDateTime createdAt;
}

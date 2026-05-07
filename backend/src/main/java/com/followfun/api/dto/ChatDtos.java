package com.followfun.api.dto;

public final class ChatDtos {

    private ChatDtos() {
    }

    public record SendChatMessageRequest(Long userId, String content, String messageType, Long mediaFileId) {
    }

    public record ChatMessageResponse(
            Long id,
            Long activityId,
            Long senderId,
            String senderName,
            String content,
            String messageType,
            String createdAt
    ) {
    }

    public record ChatConversationResponse(
            Long activityId,
            String activityName,
            Long lastMessageId,
            String lastMessageContent,
            String lastMessageTime,
            Long lastSenderId,
            String lastSenderName
    ) {
    }
}

package com.followfun.api;

import com.followfun.api.dto.ChatDtos.ChatConversationResponse;
import com.followfun.api.dto.ChatDtos.ChatMessageResponse;
import com.followfun.api.dto.ChatDtos.SendChatMessageRequest;
import com.followfun.common.ApiResponse;
import com.followfun.service.ChatService;
import java.util.List;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/activities")
public class ChatController {

    private final ChatService chatService;

    public ChatController(ChatService chatService) {
        this.chatService = chatService;
    }

    @GetMapping("/{activityId}/chat/messages")
    public ApiResponse<List<ChatMessageResponse>> messages(
            @PathVariable Long activityId,
            @RequestParam Long userId,
            @RequestParam(required = false) Long afterId
    ) {
        return ApiResponse.ok(chatService.getMessages(activityId, userId, afterId));
    }

    @PostMapping("/{activityId}/chat/messages")
    public ApiResponse<ChatMessageResponse> send(
            @PathVariable Long activityId,
            @RequestBody SendChatMessageRequest request
    ) {
        return ApiResponse.ok(chatService.sendMessage(activityId, request));
    }

    @GetMapping("/chat/conversations")
    public ApiResponse<List<ChatConversationResponse>> conversations(@RequestParam Long userId) {
        return ApiResponse.ok(chatService.getConversations(userId));
    }
}

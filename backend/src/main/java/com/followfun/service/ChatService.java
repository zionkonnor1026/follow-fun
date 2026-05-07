package com.followfun.service;

import com.followfun.api.dto.ChatDtos.ChatConversationResponse;
import com.followfun.api.dto.ChatDtos.ChatMessageResponse;
import com.followfun.api.dto.ChatDtos.SendChatMessageRequest;
import com.followfun.chat.document.ChatMessageDocument;
import com.followfun.chat.document.ChatRoomDocument;
import com.followfun.chat.document.ChatRoomMemberDocument;
import com.followfun.chat.repository.ChatMessageRepository;
import com.followfun.chat.repository.ChatRoomMemberRepository;
import com.followfun.chat.repository.ChatRoomRepository;
import com.followfun.common.BizException;
import com.followfun.common.ErrorCode;
import com.followfun.domain.entity.ActivityEntity;
import com.followfun.domain.entity.UserEntity;
import com.followfun.repository.ActivityRepository;
import com.followfun.repository.UserRepository;
import java.time.LocalDateTime;
import java.util.ArrayList;
import java.util.Collections;
import java.util.Comparator;
import java.util.List;
import org.springframework.stereotype.Service;
import org.springframework.util.StringUtils;

@Service
public class ChatService {

    private static final String MEMBER_ACTIVE = "ACTIVE";
    private static final String MESSAGE_NORMAL = "NORMAL";

    private final ChatRoomRepository roomRepository;
    private final ChatRoomMemberRepository memberRepository;
    private final ChatMessageRepository messageRepository;
    private final MongoSequenceService sequenceService;
    private final ActivityRepository activityRepository;
    private final UserRepository userRepository;

    public ChatService(
            ChatRoomRepository roomRepository,
            ChatRoomMemberRepository memberRepository,
            ChatMessageRepository messageRepository,
            MongoSequenceService sequenceService,
            ActivityRepository activityRepository,
            UserRepository userRepository
    ) {
        this.roomRepository = roomRepository;
        this.memberRepository = memberRepository;
        this.messageRepository = messageRepository;
        this.sequenceService = sequenceService;
        this.activityRepository = activityRepository;
        this.userRepository = userRepository;
    }

    public void ensureRoom(ActivityEntity activity) {
        ChatRoomDocument room = roomRepository.findById(activity.getId()).orElseGet(ChatRoomDocument::new);
        room.setActivityId(activity.getId());
        room.setActivityName(activity.getName());
        room.setOwnerId(activity.getCreatorId());
        room.setStatus(activity.getStatus().name());
        LocalDateTime now = LocalDateTime.now();
        if (room.getCreatedAt() == null) {
            room.setCreatedAt(now);
        }
        room.setUpdatedAt(now);
        roomRepository.save(room);
    }

    public void syncMember(Long activityId, Long userId) {
        ActivityEntity activity = activityRepository.findById(activityId)
                .orElseThrow(() -> new BizException(ErrorCode.NOT_FOUND, "活动不存在"));
        UserEntity user = userRepository.findById(userId)
                .orElseThrow(() -> new BizException(ErrorCode.NOT_FOUND, "用户不存在"));
        ensureRoom(activity);
        ChatRoomMemberDocument member = memberRepository
                .findByActivityIdAndUserId(activityId, userId)
                .orElseGet(ChatRoomMemberDocument::new);
        member.setId(ChatRoomMemberDocument.makeId(activityId, userId));
        member.setActivityId(activityId);
        member.setUserId(userId);
        member.setUsername(resolveDisplayName(user));
        member.setAvatarUrl(user.getAvatarUrl());
        member.setStatus(MEMBER_ACTIVE);
        member.setMuted(false);
        if (member.getJoinedAt() == null) {
            member.setJoinedAt(LocalDateTime.now());
        }
        memberRepository.save(member);
    }

    public List<ChatMessageResponse> getMessages(Long activityId, Long userId, Long afterId) {
        assertMember(activityId, userId);
        List<ChatMessageDocument> messages;
        if (afterId != null) {
            messages = messageRepository.findByActivityIdAndIdGreaterThanOrderByIdAsc(activityId, afterId);
        } else {
            messages = new ArrayList<>(messageRepository.findTop50ByActivityIdOrderByIdDesc(activityId));
            Collections.reverse(messages);
        }
        return messages.stream().map(this::toResponse).toList();
    }

    public ChatMessageResponse sendMessage(Long activityId, SendChatMessageRequest request) {
        assertMember(activityId, request.userId());
        UserEntity sender = userRepository.findById(request.userId())
                .orElseThrow(() -> new BizException(ErrorCode.NOT_FOUND, "用户不存在"));

        ChatMessageDocument message = new ChatMessageDocument();
        message.setId(sequenceService.next("chat_message"));
        message.setActivityId(activityId);
        message.setSenderId(request.userId());
        message.setSenderName(resolveDisplayName(sender));
        message.setContent(StringUtils.hasText(request.content()) ? request.content().trim() : "");
        message.setMessageType(StringUtils.hasText(request.messageType()) ? request.messageType() : "text");
        message.setMediaFileId(request.mediaFileId());
        message.setStatus(MESSAGE_NORMAL);
        message.setCreatedAt(LocalDateTime.now());
        messageRepository.save(message);
        return toResponse(message);
    }

    public List<ChatConversationResponse> getConversations(Long userId) {
        List<ChatRoomMemberDocument> members = memberRepository.findByUserIdAndStatus(userId, MEMBER_ACTIVE);
        return members.stream()
                .map(member -> buildConversation(member.getActivityId()))
                .sorted(Comparator.comparing(ChatConversationResponse::lastMessageTime,
                        Comparator.nullsLast(Comparator.reverseOrder())))
                .toList();
    }

    private ChatConversationResponse buildConversation(Long activityId) {
        ChatRoomDocument room = roomRepository.findById(activityId).orElse(null);
        ChatMessageDocument lastMessage = messageRepository.findTopByActivityIdOrderByIdDesc(activityId).orElse(null);
        return new ChatConversationResponse(
                activityId,
                room == null ? "" : room.getActivityName(),
                lastMessage == null ? null : lastMessage.getId(),
                lastMessage == null ? null : lastMessage.getContent(),
                lastMessage == null ? null : lastMessage.getCreatedAt().toString(),
                lastMessage == null ? null : lastMessage.getSenderId(),
                lastMessage == null ? null : lastMessage.getSenderName()
        );
    }

    private void assertMember(Long activityId, Long userId) {
        memberRepository.findByActivityIdAndUserId(activityId, userId)
                .filter(member -> MEMBER_ACTIVE.equals(member.getStatus()))
                .orElseThrow(() -> new BizException(ErrorCode.FORBIDDEN, "你还不是该活动聊天室成员"));
    }

    private ChatMessageResponse toResponse(ChatMessageDocument message) {
        return new ChatMessageResponse(
                message.getId(),
                message.getActivityId(),
                message.getSenderId(),
                message.getSenderName(),
                message.getContent(),
                message.getMessageType(),
                message.getCreatedAt().toString()
        );
    }

    private String resolveDisplayName(UserEntity user) {
        return StringUtils.hasText(user.getDisplayName()) ? user.getDisplayName() : user.getUsername();
    }
}

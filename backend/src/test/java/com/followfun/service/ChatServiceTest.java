package com.followfun.service;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.when;

import com.followfun.TestFixtures;
import com.followfun.api.dto.ChatDtos.ChatMessageResponse;
import com.followfun.api.dto.ChatDtos.SendChatMessageRequest;
import com.followfun.chat.document.ChatMessageDocument;
import com.followfun.chat.document.ChatRoomMemberDocument;
import com.followfun.chat.repository.ChatMessageRepository;
import com.followfun.chat.repository.ChatRoomMemberRepository;
import com.followfun.chat.repository.ChatRoomRepository;
import com.followfun.common.BizException;
import com.followfun.repository.ActivityRepository;
import com.followfun.repository.UserRepository;
import java.util.Optional;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

@ExtendWith(MockitoExtension.class)
class ChatServiceTest {

    @Mock
    private ChatRoomRepository roomRepository;

    @Mock
    private ChatRoomMemberRepository memberRepository;

    @Mock
    private ChatMessageRepository messageRepository;

    @Mock
    private MongoSequenceService sequenceService;

    @Mock
    private ActivityRepository activityRepository;

    @Mock
    private UserRepository userRepository;

    private ChatService chatService;

    @BeforeEach
    void setUp() {
        chatService = new ChatService(
                roomRepository,
                memberRepository,
                messageRepository,
                sequenceService,
                activityRepository,
                userRepository
        );
    }

    @Test
    void sendMessageShouldRejectNonMember() {
        when(memberRepository.findByActivityIdAndUserId(10L, 2L)).thenReturn(Optional.empty());

        assertThatThrownBy(() -> chatService.sendMessage(
                10L,
                new SendChatMessageRequest(2L, "hello", "text", null)
        ))
                .isInstanceOf(BizException.class)
                .hasMessage("你还不是该活动聊天室成员");
    }

    @Test
    void sendMessageShouldPersistMongoMessageForActiveMember() {
        ChatRoomMemberDocument member = new ChatRoomMemberDocument();
        member.setStatus("ACTIVE");
        when(memberRepository.findByActivityIdAndUserId(10L, 2L)).thenReturn(Optional.of(member));
        when(userRepository.findById(2L)).thenReturn(Optional.of(TestFixtures.user(2L)));
        when(sequenceService.next("chat_message")).thenReturn(100L);
        when(messageRepository.save(any(ChatMessageDocument.class))).thenAnswer(invocation -> invocation.getArgument(0));

        ChatMessageResponse response = chatService.sendMessage(
                10L,
                new SendChatMessageRequest(2L, "hello", "text", null)
        );

        assertThat(response.id()).isEqualTo(100L);
        assertThat(response.activityId()).isEqualTo(10L);
        assertThat(response.senderId()).isEqualTo(2L);
        assertThat(response.content()).isEqualTo("hello");
    }
}

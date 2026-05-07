package com.followfun.websocket;

import java.net.URI;
import java.util.Map;
import java.util.Set;
import java.util.concurrent.ConcurrentHashMap;
import org.springframework.stereotype.Component;
import org.springframework.web.socket.CloseStatus;
import org.springframework.web.socket.TextMessage;
import org.springframework.web.socket.WebSocketSession;
import org.springframework.web.socket.handler.TextWebSocketHandler;

@Component
public class ActivityWebSocketHandler extends TextWebSocketHandler {

    private final Map<Long, Set<WebSocketSession>> activitySessions = new ConcurrentHashMap<>();

    @Override
    public void afterConnectionEstablished(WebSocketSession session) {
        Long activityId = resolveActivityId(session.getUri());
        if (activityId != null) {
            session.getAttributes().put("activityId", activityId);
            activitySessions.computeIfAbsent(activityId, key -> ConcurrentHashMap.newKeySet()).add(session);
        }
    }

    @Override
    public void afterConnectionClosed(WebSocketSession session, CloseStatus status) {
        Object activityId = session.getAttributes().get("activityId");
        if (activityId instanceof Long id) {
            Set<WebSocketSession> sessions = activitySessions.get(id);
            if (sessions != null) {
                sessions.remove(session);
            }
        }
    }

    public void broadcast(Long activityId, String payload) {
        Set<WebSocketSession> sessions = activitySessions.get(activityId);
        if (sessions == null || sessions.isEmpty()) {
            return;
        }
        TextMessage message = new TextMessage(payload);
        for (WebSocketSession session : sessions) {
            if (session.isOpen()) {
                try {
                    session.sendMessage(message);
                } catch (Exception ignored) {
                    // Broken sessions are removed by close callbacks.
                }
            }
        }
    }

    private Long resolveActivityId(URI uri) {
        if (uri == null || uri.getQuery() == null) {
            return null;
        }
        String[] params = uri.getQuery().split("&");
        for (String param : params) {
            String[] pair = param.split("=");
            if (pair.length == 2 && "activityId".equals(pair[0])) {
                try {
                    return Long.valueOf(pair[1]);
                } catch (NumberFormatException ignored) {
                    return null;
                }
            }
        }
        return null;
    }
}

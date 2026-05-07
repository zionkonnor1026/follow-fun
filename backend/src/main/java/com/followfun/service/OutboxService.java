package com.followfun.service;

import com.followfun.domain.entity.OutboxEventEntity;
import com.followfun.domain.enums.OutboxStatus;
import com.followfun.repository.OutboxEventRepository;
import java.time.LocalDateTime;
import java.util.List;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class OutboxService {

    private static final Logger LOGGER = LoggerFactory.getLogger(OutboxService.class);

    private final OutboxEventRepository outboxEventRepository;

    public OutboxService(OutboxEventRepository outboxEventRepository) {
        this.outboxEventRepository = outboxEventRepository;
    }

    @Transactional
    public void append(String eventType, String bizType, String bizId, String payload) {
        OutboxEventEntity event = new OutboxEventEntity();
        event.setEventType(eventType);
        event.setBizType(bizType);
        event.setBizId(bizId);
        event.setPayload(payload);
        event.setStatus(OutboxStatus.INIT);
        event.setNextRetryTime(LocalDateTime.now());
        outboxEventRepository.save(event);
    }

    @Scheduled(fixedDelay = 5000)
    @Transactional
    public void poll() {
        List<OutboxEventEntity> events = outboxEventRepository
                .findTop50ByStatusInAndNextRetryTimeLessThanEqualOrderByCreatedAtAsc(
                        List.of(OutboxStatus.INIT, OutboxStatus.FAILED),
                        LocalDateTime.now()
                );
        for (OutboxEventEntity event : events) {
            try {
                event.setStatus(OutboxStatus.PROCESSING);
                outboxEventRepository.save(event);
                handle(event);
                event.setStatus(OutboxStatus.DONE);
                event.setLastError(null);
            } catch (Exception exception) {
                int nextRetryCount = event.getRetryCount() + 1;
                event.setRetryCount(nextRetryCount);
                event.setStatus(OutboxStatus.FAILED);
                event.setNextRetryTime(LocalDateTime.now().plusSeconds(Math.min(300, nextRetryCount * 10L)));
                event.setLastError(exception.getMessage());
                LOGGER.warn("Outbox event failed, id={}, type={}", event.getId(), event.getEventType(), exception);
            }
            outboxEventRepository.save(event);
        }
    }

    private void handle(OutboxEventEntity event) {
        LOGGER.info("Outbox event handled, id={}, type={}, bizId={}", event.getId(), event.getEventType(), event.getBizId());
    }
}

package com.followfun.api.dto;

import java.math.BigDecimal;
import java.time.LocalDateTime;

public final class LocationDtos {

    private LocationDtos() {
    }

    public record ShareLocationRequest(
            Long userId,
            BigDecimal latitude,
            BigDecimal longitude,
            BigDecimal accuracyMeters,
            LocalDateTime locatedAt
    ) {
    }

    public record ParticipantLocationResponse(
            Long userId,
            String username,
            BigDecimal latitude,
            BigDecimal longitude,
            String address,
            String updatedAt,
            boolean attended
    ) {
    }
}

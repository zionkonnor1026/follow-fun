package com.followfun.api.dto;

import java.math.BigDecimal;

public final class PlaceDtos {

    private PlaceDtos() {
    }

    public record PlaceResponse(
            String title,
            String address,
            BigDecimal latitude,
            BigDecimal longitude,
            String source
    ) {
    }
}

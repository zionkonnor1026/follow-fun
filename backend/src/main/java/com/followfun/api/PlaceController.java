package com.followfun.api;

import com.followfun.api.dto.PlaceDtos.PlaceResponse;
import com.followfun.common.ApiResponse;
import com.followfun.service.PlaceService;
import java.math.BigDecimal;
import java.util.List;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/places")
public class PlaceController {

    private final PlaceService placeService;

    public PlaceController(PlaceService placeService) {
        this.placeService = placeService;
    }

    @GetMapping("/search")
    public ApiResponse<List<PlaceResponse>> search(@RequestParam String query) {
        return ApiResponse.ok(placeService.search(query));
    }

    @GetMapping("/nearby")
    public ApiResponse<List<PlaceResponse>> nearby(
            @RequestParam BigDecimal latitude,
            @RequestParam BigDecimal longitude
    ) {
        return ApiResponse.ok(placeService.nearby(latitude, longitude));
    }
}

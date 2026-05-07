package com.followfun.api;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.multipart;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import com.followfun.api.dto.ActivityDtos.ActivityCreateRequest;
import com.followfun.api.dto.ActivityDtos.ActivityResponse;
import com.followfun.common.GlobalExceptionHandler;
import com.followfun.service.ActivityService;
import java.math.BigDecimal;
import java.util.List;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.mockito.ArgumentCaptor;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.setup.MockMvcBuilders;

class ActivityControllerTest {

    private ActivityService activityService;
    private MockMvc mockMvc;

    @BeforeEach
    void setUp() {
        activityService = org.mockito.Mockito.mock(ActivityService.class);
        mockMvc = MockMvcBuilders
                .standaloneSetup(new ActivityController(activityService))
                .setControllerAdvice(new GlobalExceptionHandler())
                .build();
    }

    @Test
    void createShouldBindMultipartFormUsedByFlutterClient() throws Exception {
        ActivityResponse response = new ActivityResponse(
                10L,
                "爬山",
                "翠华山",
                "2026-05-01T09:00",
                BigDecimal.valueOf(20),
                1L,
                "团长",
                null,
                "meeting point",
                "current location",
                new BigDecimal("34.0000000"),
                new BigDecimal("108.0000000"),
                "APPROVED",
                0,
                0,
                1,
                10,
                BigDecimal.valueOf(0.5),
                3,
                BigDecimal.valueOf(0.8),
                BigDecimal.ONE,
                2,
                BigDecimal.valueOf(0.2),
                200,
                true,
                List.of(),
                List.of("团长")
        );
        when(activityService.create(any(ActivityCreateRequest.class))).thenReturn(response);

        mockMvc.perform(multipart("/activities")
                        .param("userId", "1")
                        .param("name", "爬山")
                        .param("description", "翠华山")
                        .param("activityDate", "2026-05-01T09:00:00")
                        .param("contractAmount", "20")
                        .param("latitude", "34.0000000")
                        .param("longitude", "108.0000000")
                        .param("locationName", "集合点")
                        .param("address", "用户当前位置")
                        .param("checkinDistanceMeters", "200")
                        .param("allowMemberDirectMessage", "true"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.success").value(true))
                .andExpect(jsonPath("$.data.id").value(10));

        ArgumentCaptor<ActivityCreateRequest> requestCaptor = ArgumentCaptor.forClass(ActivityCreateRequest.class);
        verify(activityService).create(requestCaptor.capture());
        assertThat(requestCaptor.getValue().userId()).isEqualTo(1L);
        assertThat(requestCaptor.getValue().name()).isEqualTo("爬山");
        assertThat(requestCaptor.getValue().latitude()).isEqualByComparingTo("34.0000000");
        assertThat(requestCaptor.getValue().longitude()).isEqualByComparingTo("108.0000000");
    }
}

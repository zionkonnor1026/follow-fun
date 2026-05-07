package com.followfun.api.dto;

import java.math.BigDecimal;
import java.util.List;

public final class ActivityDtos {

    private ActivityDtos() {
    }

    public record ActivityCreateRequest(
            Long userId,
            String name,
            String description,
            String activityDate,
            BigDecimal contractAmount,
            String imageUrl,
            String locationName,
            String address,
            BigDecimal latitude,
            BigDecimal longitude,
            Integer refundBeforeMinutes,
            BigDecimal refundBeforeMinutesRate,
            Integer refundBeforeHours,
            BigDecimal refundBeforeHoursRate,
            BigDecimal refundBeforeEarlyRate,
            Integer lateArrivalWindowHours,
            BigDecimal lateArrivalPenaltyRate,
            Integer checkinDistanceMeters,
            Boolean allowMemberDirectMessage
    ) {
    }

    public record ActivityResponse(
            Long id,
            String name,
            String description,
            String activityDate,
            BigDecimal contractAmount,
            Long creatorId,
            String creatorName,
            String imageBase64,
            String locationName,
            String address,
            BigDecimal latitude,
            BigDecimal longitude,
            String joinStatus,
            int pendingCount,
            int quitRequestedCount,
            int approvedCount,
            int refundBeforeMinutes,
            BigDecimal refundBeforeMinutesRate,
            int refundBeforeHours,
            BigDecimal refundBeforeHoursRate,
            BigDecimal refundBeforeEarlyRate,
            int lateArrivalWindowHours,
            BigDecimal lateArrivalPenaltyRate,
            int checkinDistanceMeters,
            boolean allowMemberDirectMessage,
            List<String> approvedParticipantAvatars,
            List<String> approvedParticipantNames
    ) {
    }

    public record ParticipantResponse(
            Long id,
            Long userId,
            String username,
            String avatar,
            String email,
            String phone,
            String status,
            boolean quitRequested,
            String gender,
            boolean realNameVerified
    ) {
    }

    public record QuitPolicyPreviewResponse(
            String ruleMatched,
            BigDecimal refundRate,
            BigDecimal refundAmount,
            BigDecimal penaltyAmount,
            String message
    ) {
    }
}

package com.followfun.domain.entity;

import com.followfun.domain.enums.ActivityStatus;
import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.EnumType;
import jakarta.persistence.Enumerated;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.PrePersist;
import jakarta.persistence.PreUpdate;
import jakarta.persistence.Table;
import java.math.BigDecimal;
import java.time.LocalDateTime;
import lombok.Getter;
import lombok.Setter;

@Getter
@Setter
@Entity
@Table(name = "activity")
public class ActivityEntity {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @Column(name = "creator_id", nullable = false)
    private Long creatorId;

    @Column(nullable = false, length = 120)
    private String name;

    @Column(columnDefinition = "TEXT")
    private String description;

    @Column(name = "activity_date", nullable = false)
    private LocalDateTime activityDate;

    @Column(name = "contract_points", nullable = false)
    private Integer contractPoints = 0;

    @Column(name = "image_url", length = 512)
    private String imageUrl;

    @Column(name = "location_name", length = 255)
    private String locationName;

    @Column(length = 255)
    private String address;

    @Column(precision = 10, scale = 7)
    private BigDecimal latitude;

    @Column(precision = 10, scale = 7)
    private BigDecimal longitude;

    @Column(name = "checkin_distance_meters", nullable = false)
    private Integer checkinDistanceMeters = 200;

    @Column(name = "refund_before_minutes", nullable = false)
    private Integer refundBeforeMinutes = 10;

    @Column(name = "refund_before_minutes_rate", nullable = false, precision = 5, scale = 4)
    private BigDecimal refundBeforeMinutesRate = BigDecimal.valueOf(0.5);

    @Column(name = "refund_before_hours", nullable = false)
    private Integer refundBeforeHours = 3;

    @Column(name = "refund_before_hours_rate", nullable = false, precision = 5, scale = 4)
    private BigDecimal refundBeforeHoursRate = BigDecimal.valueOf(0.8);

    @Column(name = "refund_before_early_rate", nullable = false, precision = 5, scale = 4)
    private BigDecimal refundBeforeEarlyRate = BigDecimal.ONE;

    @Column(name = "late_arrival_window_hours", nullable = false)
    private Integer lateArrivalWindowHours = 2;

    @Column(name = "late_arrival_penalty_rate", nullable = false, precision = 5, scale = 4)
    private BigDecimal lateArrivalPenaltyRate = BigDecimal.valueOf(0.2);

    @Column(name = "allow_member_direct_message", nullable = false)
    private Boolean allowMemberDirectMessage = true;

    @Enumerated(EnumType.STRING)
    @Column(nullable = false, length = 32)
    private ActivityStatus status = ActivityStatus.RECRUITING;

    @Column(name = "created_at", nullable = false, updatable = false)
    private LocalDateTime createdAt;

    @Column(name = "updated_at", nullable = false)
    private LocalDateTime updatedAt;

    @PrePersist
    public void prePersist() {
        LocalDateTime now = LocalDateTime.now();
        createdAt = now;
        updatedAt = now;
    }

    @PreUpdate
    public void preUpdate() {
        updatedAt = LocalDateTime.now();
    }
}

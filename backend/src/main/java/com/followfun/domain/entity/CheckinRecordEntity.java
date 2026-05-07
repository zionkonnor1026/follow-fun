package com.followfun.domain.entity;

import com.followfun.domain.enums.CheckinResult;
import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.EnumType;
import jakarta.persistence.Enumerated;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.PrePersist;
import jakarta.persistence.Table;
import java.math.BigDecimal;
import java.time.LocalDateTime;
import lombok.Getter;
import lombok.Setter;

@Getter
@Setter
@Entity
@Table(name = "checkin_record")
public class CheckinRecordEntity {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @Column(name = "activity_id", nullable = false)
    private Long activityId;

    @Column(name = "user_id", nullable = false)
    private Long userId;

    @Column(nullable = false, precision = 10, scale = 7)
    private BigDecimal latitude;

    @Column(nullable = false, precision = 10, scale = 7)
    private BigDecimal longitude;

    @Column(name = "accuracy_meters", precision = 10, scale = 2)
    private BigDecimal accuracyMeters;

    @Column(name = "distance_meters", precision = 12, scale = 2)
    private BigDecimal distanceMeters;

    @Enumerated(EnumType.STRING)
    @Column(nullable = false, length = 32)
    private CheckinResult result;

    @Column(name = "failure_reason", length = 255)
    private String failureReason;

    @Column(name = "client_located_at")
    private LocalDateTime clientLocatedAt;

    @Column(name = "server_received_at", nullable = false, updatable = false)
    private LocalDateTime serverReceivedAt;

    @Column(name = "device_info", length = 255)
    private String deviceInfo;

    @Column(name = "ip_address", length = 64)
    private String ipAddress;

    @Column(name = "rule_version", nullable = false, length = 32)
    private String ruleVersion = "v1";

    @PrePersist
    public void prePersist() {
        serverReceivedAt = LocalDateTime.now();
    }
}

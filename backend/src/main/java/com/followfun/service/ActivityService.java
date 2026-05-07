package com.followfun.service;

import com.followfun.api.dto.ActivityDtos.ActivityCreateRequest;
import com.followfun.api.dto.ActivityDtos.ActivityResponse;
import com.followfun.api.dto.ActivityDtos.ParticipantResponse;
import com.followfun.api.dto.ActivityDtos.QuitPolicyPreviewResponse;
import com.followfun.common.BizException;
import com.followfun.common.ErrorCode;
import com.followfun.config.AppProperties;
import com.followfun.domain.entity.ActivityEntity;
import com.followfun.domain.entity.ActivityParticipantEntity;
import com.followfun.domain.entity.UserEntity;
import com.followfun.domain.enums.ActivityStatus;
import com.followfun.domain.enums.ParticipantStatus;
import com.followfun.repository.ActivityParticipantRepository;
import com.followfun.repository.ActivityRepository;
import com.followfun.repository.UserRepository;
import java.math.BigDecimal;
import java.time.LocalDateTime;
import java.util.Comparator;
import java.util.List;
import java.util.Set;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.util.StringUtils;

@Service
public class ActivityService {

    private static final Set<ParticipantStatus> APPROVED_STATUSES = Set.of(
            ParticipantStatus.APPROVED,
            ParticipantStatus.ARRIVED,
            ParticipantStatus.LATE,
            ParticipantStatus.COMPLETED
    );

    private final AppProperties appProperties;
    private final ActivityRepository activityRepository;
    private final ActivityParticipantRepository participantRepository;
    private final UserRepository userRepository;
    private final PointsService pointsService;
    private final ChatService chatService;

    public ActivityService(
            AppProperties appProperties,
            ActivityRepository activityRepository,
            ActivityParticipantRepository participantRepository,
            UserRepository userRepository,
            PointsService pointsService,
            ChatService chatService
    ) {
        this.appProperties = appProperties;
        this.activityRepository = activityRepository;
        this.participantRepository = participantRepository;
        this.userRepository = userRepository;
        this.pointsService = pointsService;
        this.chatService = chatService;
    }

    public List<ActivityResponse> listActivities(Long userId, String keyword, String sortBy, String sortOrder) {
        List<ActivityEntity> activities = StringUtils.hasText(keyword)
                ? activityRepository.search(keyword)
                : activityRepository.findByStatusInOrderByActivityDateAsc(
                        List.of(ActivityStatus.RECRUITING, ActivityStatus.FORMED, ActivityStatus.IN_PROGRESS));
        return sortActivities(activities, sortBy, sortOrder).stream()
                .map(activity -> toActivityResponse(activity, userId))
                .toList();
    }

    public List<ActivityResponse> listByCreator(Long creatorId) {
        return activityRepository.findByCreatorIdOrderByActivityDateDesc(creatorId).stream()
                .map(activity -> toActivityResponse(activity, creatorId))
                .toList();
    }

    public List<ActivityResponse> listByParticipant(Long userId) {
        return participantRepository.findByUserIdOrderByCreatedAtDesc(userId).stream()
                .map(participant -> getActivity(participant.getActivityId()))
                .map(activity -> toActivityResponse(activity, userId))
                .toList();
    }

    @Transactional
    public ActivityResponse create(ActivityCreateRequest request) {
        validateCreateRequest(request);
        UserEntity creator = getUser(request.userId());
        ActivityEntity activity = new ActivityEntity();
        activity.setCreatorId(creator.getId());
        activity.setName(required(request.name(), "活动名称不能为空"));
        activity.setDescription(request.description());
        activity.setActivityDate(LocalDateTime.parse(required(request.activityDate(), "活动时间不能为空")));
        activity.setContractPoints(toPoints(request.contractAmount()));
        activity.setImageUrl(request.imageUrl());
        activity.setLocationName(request.locationName());
        activity.setAddress(request.address());
        activity.setLatitude(request.latitude());
        activity.setLongitude(request.longitude());
        activity.setCheckinDistanceMeters(
                request.checkinDistanceMeters() == null
                        ? appProperties.checkin().defaultRadiusMeters()
                        : request.checkinDistanceMeters());
        if (request.refundBeforeMinutes() != null) {
            activity.setRefundBeforeMinutes(request.refundBeforeMinutes());
        }
        if (request.refundBeforeMinutesRate() != null) {
            activity.setRefundBeforeMinutesRate(request.refundBeforeMinutesRate());
        }
        if (request.refundBeforeHours() != null) {
            activity.setRefundBeforeHours(request.refundBeforeHours());
        }
        if (request.refundBeforeHoursRate() != null) {
            activity.setRefundBeforeHoursRate(request.refundBeforeHoursRate());
        }
        if (request.refundBeforeEarlyRate() != null) {
            activity.setRefundBeforeEarlyRate(request.refundBeforeEarlyRate());
        }
        if (request.lateArrivalWindowHours() != null) {
            activity.setLateArrivalWindowHours(request.lateArrivalWindowHours());
        }
        if (request.lateArrivalPenaltyRate() != null) {
            activity.setLateArrivalPenaltyRate(request.lateArrivalPenaltyRate());
        }
        if (request.allowMemberDirectMessage() != null) {
            activity.setAllowMemberDirectMessage(request.allowMemberDirectMessage());
        }
        activityRepository.save(activity);

        ActivityParticipantEntity owner = new ActivityParticipantEntity();
        owner.setActivityId(activity.getId());
        owner.setUserId(creator.getId());
        owner.setStatus(ParticipantStatus.APPROVED);
        owner.setQuitRequested(false);
        owner.setAttended(false);
        participantRepository.save(owner);
        chatService.ensureRoom(activity);
        chatService.syncMember(activity.getId(), creator.getId());
        return toActivityResponse(activity, creator.getId());
    }

    private void validateCreateRequest(ActivityCreateRequest request) {
        if (request.userId() == null) {
            throw new BizException(ErrorCode.BAD_REQUEST, "创建人不能为空");
        }
        if (request.contractAmount() != null && request.contractAmount().compareTo(BigDecimal.ZERO) < 0) {
            throw new BizException(ErrorCode.BAD_REQUEST, "契约积分不能为负数");
        }
        if (request.latitude() == null || request.longitude() == null) {
            throw new BizException(ErrorCode.BAD_REQUEST, "集合点经纬度不能为空");
        }
    }

    @Transactional
    public void join(Long activityId, Long userId) {
        ActivityEntity activity = getActivity(activityId);
        if (activity.getStatus() == ActivityStatus.CANCELLED || activity.getStatus() == ActivityStatus.FINISHED) {
            throw new BizException(ErrorCode.BAD_REQUEST, "活动当前不可加入");
        }
        participantRepository.findByActivityIdAndUserId(activityId, userId)
                .ifPresent(participant -> {
                    throw new BizException(ErrorCode.CONFLICT, "你已加入或操作过该活动");
                });

        pointsService.freezeForActivity(userId, activityId, activity.getContractPoints());
        ActivityParticipantEntity participant = new ActivityParticipantEntity();
        participant.setActivityId(activityId);
        participant.setUserId(userId);
        participant.setStatus(ParticipantStatus.APPROVED);
        participant.setQuitRequested(false);
        participant.setAttended(false);
        participantRepository.save(participant);
        chatService.syncMember(activityId, userId);
    }

    @Transactional
    public void quit(Long activityId, Long userId) {
        ActivityParticipantEntity participant = participantRepository.findByActivityIdAndUserId(activityId, userId)
                .orElseThrow(() -> new BizException(ErrorCode.NOT_FOUND, "报名记录不存在"));
        if (participant.getStatus() == ParticipantStatus.QUIT) {
            return;
        }
        participant.setStatus(ParticipantStatus.QUIT);
        participant.setQuitRequested(false);
        participantRepository.save(participant);
        pointsService.releaseForActivity(userId, activityId);
    }

    @Transactional
    public void requestQuit(Long activityId, Long userId) {
        ActivityParticipantEntity participant = participantRepository.findByActivityIdAndUserId(activityId, userId)
                .orElseThrow(() -> new BizException(ErrorCode.NOT_FOUND, "报名记录不存在"));
        participant.setQuitRequested(true);
        participantRepository.save(participant);
    }

    @Transactional
    public QuitPolicyPreviewResponse requestQuitWithConfirm(Long activityId, Long userId, boolean confirmed) {
        QuitPolicyPreviewResponse preview = quitPreview(activityId, userId);
        if (confirmed) {
            quit(activityId, userId);
        } else {
            requestQuit(activityId, userId);
        }
        return preview;
    }

    public QuitPolicyPreviewResponse quitPreview(Long activityId, Long userId) {
        ActivityEntity activity = getActivity(activityId);
        BigDecimal contractAmount = BigDecimal.valueOf(activity.getContractPoints());
        LocalDateTime now = LocalDateTime.now();
        BigDecimal refundRate;
        String rule;
        if (now.isBefore(activity.getActivityDate().minusHours(activity.getRefundBeforeHours()))) {
            refundRate = activity.getRefundBeforeEarlyRate();
            rule = "EARLY";
        } else if (now.isBefore(activity.getActivityDate().minusMinutes(activity.getRefundBeforeMinutes()))) {
            refundRate = activity.getRefundBeforeHoursRate();
            rule = "NORMAL";
        } else {
            refundRate = activity.getRefundBeforeMinutesRate();
            rule = "LATE_QUIT";
        }
        BigDecimal refund = contractAmount.multiply(refundRate);
        BigDecimal penalty = contractAmount.subtract(refund).max(BigDecimal.ZERO);
        return new QuitPolicyPreviewResponse(rule, refundRate, refund, penalty, "退出后按当前规则返还积分");
    }

    @Transactional
    public void delete(Long activityId, Long userId) {
        ActivityEntity activity = getActivity(activityId);
        if (!activity.getCreatorId().equals(userId)) {
            throw new BizException(ErrorCode.FORBIDDEN, "只有团长可以取消活动");
        }
        activity.setStatus(ActivityStatus.CANCELLED);
        activityRepository.save(activity);
    }

    public List<ParticipantResponse> listParticipants(Long activityId) {
        return participantRepository.findByActivityIdOrderByCreatedAtAsc(activityId).stream()
                .map(this::toParticipantResponse)
                .toList();
    }

    public List<ParticipantResponse> listApprovedParticipants(Long activityId) {
        return participantRepository.findByActivityIdOrderByCreatedAtAsc(activityId).stream()
                .filter(participant -> APPROVED_STATUSES.contains(participant.getStatus()))
                .map(this::toParticipantResponse)
                .toList();
    }

    @Transactional
    public void approveParticipant(Long activityId, Long participantId) {
        ActivityParticipantEntity participant = getParticipant(participantId);
        participant.setStatus(ParticipantStatus.APPROVED);
        participant.setQuitRequested(false);
        participantRepository.save(participant);
        chatService.syncMember(activityId, participant.getUserId());
    }

    @Transactional
    public void rejectParticipant(Long participantId) {
        ActivityParticipantEntity participant = getParticipant(participantId);
        participant.setStatus(ParticipantStatus.REJECTED);
        participantRepository.save(participant);
        pointsService.releaseForActivity(participant.getUserId(), participant.getActivityId());
    }

    @Transactional
    public void approveQuit(Long participantId) {
        ActivityParticipantEntity participant = getParticipant(participantId);
        quit(participant.getActivityId(), participant.getUserId());
    }

    @Transactional
    public void rejectQuit(Long participantId) {
        ActivityParticipantEntity participant = getParticipant(participantId);
        participant.setQuitRequested(false);
        participantRepository.save(participant);
    }

    private List<ActivityEntity> sortActivities(List<ActivityEntity> activities, String sortBy, String sortOrder) {
        Comparator<ActivityEntity> comparator = switch (StringUtils.hasText(sortBy) ? sortBy : "activityDate") {
            case "contractAmount" -> Comparator.comparing(ActivityEntity::getContractPoints);
            case "createdAt" -> Comparator.comparing(ActivityEntity::getCreatedAt);
            default -> Comparator.comparing(ActivityEntity::getActivityDate);
        };
        if ("desc".equalsIgnoreCase(sortOrder)) {
            comparator = comparator.reversed();
        }
        return activities.stream().sorted(comparator).toList();
    }

    private ActivityResponse toActivityResponse(ActivityEntity activity, Long viewerId) {
        UserEntity creator = getUser(activity.getCreatorId());
        List<ActivityParticipantEntity> participants = participantRepository.findByActivityIdOrderByCreatedAtAsc(activity.getId());
        List<ActivityParticipantEntity> approved = participants.stream()
                .filter(participant -> APPROVED_STATUSES.contains(participant.getStatus()))
                .toList();
        String joinStatus = viewerId == null ? null : participantRepository.findByActivityIdAndUserId(activity.getId(), viewerId)
                .map(participant -> participant.getStatus().name())
                .orElse(null);
        List<String> avatars = approved.stream()
                .map(participant -> getUser(participant.getUserId()).getAvatarUrl())
                .filter(StringUtils::hasText)
                .toList();
        List<String> names = approved.stream()
                .map(participant -> resolveDisplayName(getUser(participant.getUserId())))
                .toList();
        return new ActivityResponse(
                activity.getId(),
                activity.getName(),
                activity.getDescription(),
                activity.getActivityDate().toString(),
                BigDecimal.valueOf(activity.getContractPoints()),
                activity.getCreatorId(),
                resolveDisplayName(creator),
                activity.getImageUrl(),
                activity.getLocationName(),
                activity.getAddress(),
                activity.getLatitude(),
                activity.getLongitude(),
                joinStatus,
                (int) participants.stream().filter(p -> p.getStatus() == ParticipantStatus.PENDING).count(),
                (int) participants.stream().filter(ActivityParticipantEntity::getQuitRequested).count(),
                approved.size(),
                activity.getRefundBeforeMinutes(),
                activity.getRefundBeforeMinutesRate(),
                activity.getRefundBeforeHours(),
                activity.getRefundBeforeHoursRate(),
                activity.getRefundBeforeEarlyRate(),
                activity.getLateArrivalWindowHours(),
                activity.getLateArrivalPenaltyRate(),
                activity.getCheckinDistanceMeters(),
                Boolean.TRUE.equals(activity.getAllowMemberDirectMessage()),
                avatars,
                names
        );
    }

    private ParticipantResponse toParticipantResponse(ActivityParticipantEntity participant) {
        UserEntity user = getUser(participant.getUserId());
        return new ParticipantResponse(
                participant.getId(),
                user.getId(),
                resolveDisplayName(user),
                user.getAvatarUrl(),
                user.getEmail(),
                user.getPhone(),
                participant.getStatus().name(),
                Boolean.TRUE.equals(participant.getQuitRequested()),
                user.getGender(),
                Boolean.TRUE.equals(user.getRealNameVerified())
        );
    }

    private ActivityEntity getActivity(Long activityId) {
        return activityRepository.findById(activityId)
                .orElseThrow(() -> new BizException(ErrorCode.NOT_FOUND, "活动不存在"));
    }

    private ActivityParticipantEntity getParticipant(Long participantId) {
        return participantRepository.findById(participantId)
                .orElseThrow(() -> new BizException(ErrorCode.NOT_FOUND, "报名记录不存在"));
    }

    private UserEntity getUser(Long userId) {
        return userRepository.findById(userId)
                .orElseThrow(() -> new BizException(ErrorCode.NOT_FOUND, "用户不存在"));
    }

    private String resolveDisplayName(UserEntity user) {
        return StringUtils.hasText(user.getDisplayName()) ? user.getDisplayName() : user.getUsername();
    }

    private int toPoints(BigDecimal amount) {
        return amount == null ? 0 : amount.intValue();
    }

    private String required(String value, String message) {
        if (!StringUtils.hasText(value)) {
            throw new BizException(ErrorCode.BAD_REQUEST, message);
        }
        return value.trim();
    }
}

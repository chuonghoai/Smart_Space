package com.vn.smart_space.service.sos;

import java.time.Duration;
import java.time.LocalDateTime;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Objects;
import java.util.Set;

import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageRequest;
import org.springframework.data.domain.Sort;
import org.springframework.security.access.AccessDeniedException;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import com.vn.smart_space.consts.EEmergencyContactConsent;
import com.vn.smart_space.consts.EEmergencyContactStatus;
import com.vn.smart_space.consts.ERole;
import com.vn.smart_space.consts.ESosClientCloseReason;
import com.vn.smart_space.consts.ESosResolution;
import com.vn.smart_space.consts.ESosStatus;
import com.vn.smart_space.consts.ESosVerificationStatus;
import com.vn.smart_space.consts.EUserStatus;
import com.vn.smart_space.dto.PageResponse;
import com.vn.smart_space.dto.request.sos.CloseSosRequest;
import com.vn.smart_space.dto.request.sos.ResolveSosRequest;
import com.vn.smart_space.dto.request.sos.SosLocationRequest;
import com.vn.smart_space.dto.request.sos.StartSosRequest;
import com.vn.smart_space.dto.response.sos.SosAlertResponse;
import com.vn.smart_space.dto.response.sos.SosCountsResponse;
import com.vn.smart_space.dto.response.sos.SosLocationPointResponse;
import com.vn.smart_space.dto.response.sos.SosUserResponse;
import com.vn.smart_space.exception.BadRequestException;
import com.vn.smart_space.exception.ConflictException;
import com.vn.smart_space.exception.ResourceNotFoundException;
import com.vn.smart_space.exception.UnauthorizedException;
import com.vn.smart_space.model.EmergencyContact;
import com.vn.smart_space.model.SosAlert;
import com.vn.smart_space.model.SosLocationPoint;
import com.vn.smart_space.model.User;
import com.vn.smart_space.repository.EmergencyContactRepository;
import com.vn.smart_space.repository.SosAlertRepository;
import com.vn.smart_space.repository.SosLocationPointRepository;
import com.vn.smart_space.repository.UserRepository;
import com.vn.smart_space.utils.PhoneNumberUtils;

import lombok.AccessLevel;
import lombok.RequiredArgsConstructor;
import lombok.experimental.FieldDefaults;

/**
 * SOS của cư dân: báo toàn bộ admin và các liên hệ khẩn cấp đã đồng ý,
 * nhận vị trí định kỳ cho tới khi người gửi tự đóng hoặc admin xác minh kết thúc.
 */
@Service
@RequiredArgsConstructor
@FieldDefaults(level = AccessLevel.PRIVATE, makeFinal = true)
public class SosServiceImpl implements ISosService {

    /** Bỏ qua cập nhật vị trí dày hơn mức này (client gửi mỗi ~15 giây). */
    static final Duration MIN_LOCATION_INTERVAL = Duration.ofSeconds(5);
    static final int MAX_PAGE_SIZE = 50;
    static final List<ESosStatus> OPEN = List.of(ESosStatus.ACTIVE, ESosStatus.ACKNOWLEDGED);

    SosAlertRepository sosRepository;
    SosLocationPointRepository pointRepository;
    UserRepository userRepository;
    EmergencyContactRepository contactRepository;
    SosNotifier notifier;
    SosRateLimitService rateLimitService;

    // Cư dân

    @Override
    @Transactional
    public SosAlertResponse start(String userId, StartSosRequest request) {
        // Khoá user để hai lần bấm gần nhau không tạo hai SOS
        User user = userRepository.findByIdForUpdate(userId)
                .orElseThrow(() -> new ResourceNotFoundException("user.not_found"));
        if (user.getRole() != ERole.client || user.getStatus() != EUserStatus.active) {
            throw new AccessDeniedException("sos.forbidden");
        }

        SosAlert existing = findOpenOf(userId);
        if (existing != null) {
            boolean updated = applyLocation(existing, request.getLatitude(), request.getLongitude(),
                    request.getAccuracy());
            SosAlertResponse response = toResponse(existing, false);
            if (updated) {
                notifier.notifyLocation(response, watcherIds(existing));
            }
            return response;
        }

        enforceCooldown(userId);

        List<EmergencyContact> contacts = contactRepository.findByOwnerAndStatus(userId,
                EEmergencyContactStatus.ACCEPTED);
        LocalDateTime now = LocalDateTime.now();
        SosAlert sos = SosAlert.builder()
                .user(user)
                .status(ESosStatus.ACTIVE)
                .verificationStatus(ESosVerificationStatus.UNVERIFIED)
                .latitude(request.getLatitude())
                .longitude(request.getLongitude())
                .accuracy(request.getAccuracy())
                .lastLocationAt(now)
                .message(trimToNull(request.getMessage()))
                .notifiedContacts(contacts.size())
                .build();
        sosRepository.saveAndFlush(sos);
        savePoint(sos, now);

        SosAlertResponse response = toResponse(sos, false);
        notifier.notifyStarted(response, user, admins(), appContacts(contacts));
        return response;
    }

    @Override
    @Transactional(readOnly = true)
    public SosAlertResponse getActive(String userId) {
        SosAlert sos = findOpenOf(userId);
        return sos != null ? toResponse(sos, false) : null;
    }

    @Override
    @Transactional(readOnly = true)
    public PageResponse<SosAlertResponse> getMyHistory(String userId, String status, int page, int size) {
        List<ESosStatus> statuses = switch (status == null ? "" : status.trim().toLowerCase()) {
            case "open", "active" -> OPEN;
            case "resolved", "closed" -> List.of(ESosStatus.RESOLVED);
            case "all", "" -> List.of(ESosStatus.values());
            default -> throw new BadRequestException("sos.invalid_status");
        };
        int safePage = Math.max(1, page);
        int safeSize = Math.min(Math.max(1, size), MAX_PAGE_SIZE);
        Page<SosAlert> result = sosRepository.findByUserIdAndStatusIn(
                userId, statuses,
                PageRequest.of(safePage - 1, safeSize, Sort.by(Sort.Direction.DESC, "createdAt")));
        return toPageResponse(result, safePage, safeSize);
    }

    @Override
    @Transactional
    public SosAlertResponse updateLocation(String userId, String sosId, SosLocationRequest request) {
        SosAlert sos = findOwnedOpen(userId, sosId);
        if (applyLocation(sos, request.getLatitude(), request.getLongitude(), request.getAccuracy())) {
            SosAlertResponse response = toResponse(sos, false);
            notifier.notifyLocation(response, watcherIds(sos));
            return response;
        }
        return toResponse(sos, false);
    }

    @Override
    @Transactional
    public SosAlertResponse markSafe(String userId, String sosId, CloseSosRequest request) {
        ESosClientCloseReason reason = request != null
                ? ESosClientCloseReason.fromApi(request.getReasonType())
                : ESosClientCloseReason.NOW_SAFE;
        if (reason == null) {
            throw new BadRequestException("sos.client_reason.invalid");
        }
        String clientNote = request != null ? trimToNull(request.getReasonNote()) : null;

        SosAlert sos = findOwnedOpen(userId, sosId);
        sos.setClientCloseReason(reason);
        sos.setClientCloseNote(clientNote);
        sos.setVerificationStatus(ESosVerificationStatus.UNVERIFIED);
        close(sos, sos.getUser(), ESosResolution.SAFE_BY_USER, null);
        return notifyClosed(sos, "safe", false);
    }

    @Override
    @Transactional(readOnly = true)
    public SosAlertResponse getForViewer(String viewerId, String sosId) {
        SosAlert sos = sosRepository.findDetail(sosId)
                .orElseThrow(() -> new ResourceNotFoundException("sos.not_found"));
        String ownerId = sos.getUser().getId();
        boolean allowed = ownerId.equals(viewerId) || contactRepository
                .existsByOwnerIdAndLinkedUserIdAndStatus(ownerId, viewerId, EEmergencyContactStatus.ACCEPTED);
        if (!allowed) {
            throw new AccessDeniedException("sos.forbidden");
        }
        return toResponse(sos, true);
    }

    // Admin

    @Override
    @Transactional(readOnly = true)
    public PageResponse<SosAlertResponse> list(String status, int page, int size) {
        String normalized = status == null ? "" : status.trim().toLowerCase();
        int safePage = Math.max(1, page);
        int safeSize = Math.min(Math.max(1, size), MAX_PAGE_SIZE);

        if ("unverified".equals(normalized)) {
            Page<SosAlert> result = sosRepository.findUnverifiedByStatus(
                    ESosStatus.RESOLVED,
                    ESosVerificationStatus.UNVERIFIED,
                    PageRequest.of(safePage - 1, safeSize,
                            Sort.by(Sort.Direction.DESC, "resolvedAt")
                                    .and(Sort.by(Sort.Direction.DESC, "createdAt"))));
            return toPageResponse(result, safePage, safeSize);
        }

        List<ESosStatus> statuses = switch (normalized) {
            case "open" -> OPEN;
            case "resolved" -> List.of(ESosStatus.RESOLVED);
            case "all", "" -> List.of(ESosStatus.values());
            default -> throw new BadRequestException("sos.invalid_status");
        };
        Page<SosAlert> result = sosRepository.findByStatusIn(statuses,
                PageRequest.of(safePage - 1, safeSize, Sort.by(Sort.Direction.DESC, "createdAt")));
        return toPageResponse(result, safePage, safeSize);
    }

    @Override
    @Transactional(readOnly = true)
    public SosCountsResponse counts() {
        long openCount = sosRepository.countByStatusIn(OPEN);
        long unverifiedCount = sosRepository.countUnverifiedByStatus(
                ESosStatus.RESOLVED, ESosVerificationStatus.UNVERIFIED);
        long repeatOffenderCount = sosRepository.countActiveRepeatOffenders(
                ESosVerificationStatus.FALSE_ALARM, EUserStatus.active);
        return SosCountsResponse.builder()
                .count(openCount)
                .openCount(openCount)
                .unverifiedCount(unverifiedCount)
                .repeatOffenderCount(repeatOffenderCount)
                .build();
    }

    @Override
    @Transactional(readOnly = true)
    public SosAlertResponse getDetail(String sosId) {
        SosAlert sos = sosRepository.findDetail(sosId)
                .orElseThrow(() -> new ResourceNotFoundException("sos.not_found"));
        return toResponse(sos, true);
    }

    @Override
    @Transactional
    public SosAlertResponse acknowledge(String adminId, String sosId) {
        SosAlert sos = lockDetail(sosId);
        if (sos.getStatus() == ESosStatus.ACKNOWLEDGED) {
            throw new ConflictException("sos.already_acknowledged", SosNotifier.displayName(sos.getAcknowledgedBy()));
        }
        if (sos.getStatus() != ESosStatus.ACTIVE) {
            throw new BadRequestException("sos.already_resolved");
        }
        User admin = requireActiveAdmin(adminId);
        sos.setStatus(ESosStatus.ACKNOWLEDGED);
        sos.setAcknowledgedBy(admin);
        sos.setAcknowledgedAt(LocalDateTime.now());

        SosAlertResponse response = toResponse(sos, false);
        notifier.notifyAcknowledged(response, sos.getUser(), admin, watcherIds(sos));
        return response;
    }

    @Override
    @Transactional
    public SosAlertResponse resolve(String adminId, String sosId, ResolveSosRequest request) {
        SosAlert sos = lockDetail(sosId);
        if (!sos.getStatus().isOpen()) {
            throw new BadRequestException("sos.already_resolved");
        }
        if (sos.getStatus() == ESosStatus.ACKNOWLEDGED
                && sos.getAcknowledgedBy() != null
                && !Objects.equals(sos.getAcknowledgedBy().getId(), adminId)) {
            throw new ConflictException("sos.resolve.assigned_to_other",
                    SosNotifier.displayName(sos.getAcknowledgedBy()));
        }
        User admin = requireActiveAdmin(adminId);

        ESosResolution resolution = request.isFalseAlarm()
                ? ESosResolution.FALSE_ALARM
                : ESosResolution.RESOLVED_BY_ADMIN;
        ESosVerificationStatus verdict = request.isFalseAlarm()
                ? ESosVerificationStatus.FALSE_ALARM
                : ESosVerificationStatus.REAL_SOS;
        String note = trimToNull(request.getNote());
        LocalDateTime now = LocalDateTime.now();

        close(sos, admin, resolution, note, now);
        sos.setVerificationStatus(verdict);
        sos.setVerifiedBy(admin);
        sos.setVerifiedAt(now);
        sos.setVerificationNote(note);

        return notifyClosed(sos, request.isFalseAlarm() ? "false_alarm" : "handled", true);
    }

    @Override
    @Transactional
    public SosAlertResponse verify(String adminId, String sosId, ResolveSosRequest request) {
        SosAlert sos = lockDetail(sosId);
        if (sos.getStatus().isOpen()) {
            throw new BadRequestException("sos.must_be_closed_to_verify");
        }
        ESosVerificationStatus currentVerification = effectiveVerification(sos);
        if (currentVerification != ESosVerificationStatus.UNVERIFIED) {
            throw new BadRequestException("sos.already_verified");
        }
        User admin = requireActiveAdmin(adminId);

        ESosVerificationStatus verdict = request.isFalseAlarm()
                ? ESosVerificationStatus.FALSE_ALARM
                : ESosVerificationStatus.REAL_SOS;
        String note = trimToNull(request.getNote());
        LocalDateTime now = LocalDateTime.now();

        sos.setVerificationStatus(verdict);
        sos.setVerifiedBy(admin);
        sos.setVerifiedAt(now);
        sos.setVerificationNote(note);

        if (verdict == ESosVerificationStatus.FALSE_ALARM && isWithinFalseAlarmCooldownWindow(sos, now)) {
            rateLimitService.recordCooldown(sos.getUser().getId(), ESosResolution.FALSE_ALARM);
        }

        SosAlertResponse response = toResponse(sos, false);
        notifier.notifyVerified(response, watcherIds(sos));
        return response;
    }

    // Helpers

    private User requireActiveAdmin(String adminId) {
        User admin = userRepository.findById(adminId)
                .orElseThrow(() -> new UnauthorizedException("auth.unauthorized"));
        if (admin.getRole() != ERole.admin || admin.getStatus() != EUserStatus.active) {
            throw new UnauthorizedException("auth.unauthorized");
        }
        return admin;
    }

    private boolean isWithinFalseAlarmCooldownWindow(SosAlert sos, LocalDateTime now) {
        long windowSeconds = rateLimitService.getFalseAlarmCooldownSeconds();
        if (windowSeconds <= 0) {
            return false;
        }
        LocalDateTime referenceTime = sos.getResolvedAt() != null ? sos.getResolvedAt()
                : (sos.getCreatedAt() != null ? sos.getCreatedAt() : sos.getLastLocationAt());
        return referenceTime != null && !referenceTime.isBefore(now.minusSeconds(windowSeconds));
    }

    private SosAlert findOpenOf(String userId) {
        List<SosAlert> open = sosRepository.findByUserAndStatuses(userId, OPEN);
        return open.isEmpty() ? null : open.get(0);
    }

    private SosAlert findOwnedOpen(String userId, String sosId) {
        SosAlert sos = lockDetail(sosId);
        if (!sos.getUser().getId().equals(userId)) {
            throw new AccessDeniedException("sos.forbidden");
        }
        if (!sos.getStatus().isOpen()) {
            throw new BadRequestException("sos.already_resolved");
        }
        return sos;
    }

    /**
     * Khoá dòng trước khi đọc để các thao tác đổi trạng thái đồng thời chỉ một bên thắng.
     */
    private SosAlert lockDetail(String sosId) {
        sosRepository.lockById(sosId).orElseThrow(() -> new ResourceNotFoundException("sos.not_found"));
        return sosRepository.findDetail(sosId)
                .orElseThrow(() -> new ResourceNotFoundException("sos.not_found"));
    }

    /** Trả về false nếu bị bỏ qua vì gửi quá dày. */
    private boolean applyLocation(SosAlert sos, Double latitude, Double longitude, Double accuracy) {
        LocalDateTime now = LocalDateTime.now();
        if (sos.getLastLocationAt() != null
                && Duration.between(sos.getLastLocationAt(), now).compareTo(MIN_LOCATION_INTERVAL) < 0) {
            return false;
        }
        sos.setLatitude(latitude);
        sos.setLongitude(longitude);
        sos.setAccuracy(accuracy);
        sos.setLastLocationAt(now);
        savePoint(sos, now);
        return true;
    }

    private void savePoint(SosAlert sos, LocalDateTime at) {
        pointRepository.save(SosLocationPoint.builder()
                .sosAlert(sos)
                .latitude(sos.getLatitude())
                .longitude(sos.getLongitude())
                .accuracy(sos.getAccuracy())
                .recordedAt(at)
                .build());
    }

    private static void close(SosAlert sos, User by, ESosResolution resolution, String note) {
        close(sos, by, resolution, note, LocalDateTime.now());
    }

    private static void close(SosAlert sos, User by, ESosResolution resolution, String note, LocalDateTime at) {
        sos.setStatus(ESosStatus.RESOLVED);
        sos.setResolution(resolution);
        sos.setResolvedBy(by);
        sos.setResolvedAt(at);
        sos.setResolutionNote(note);
    }

    private void enforceCooldown(String userId) {
        long remainingSeconds = rateLimitService.getRemainingCooldownSeconds(userId);
        if (remainingSeconds <= 0) {
            return;
        }
        if (remainingSeconds >= 60) {
            long minutes = (remainingSeconds + 59) / 60;
            throw new BadRequestException("sos.cooldown.minutes", minutes);
        }
        throw new BadRequestException("sos.cooldown.seconds", remainingSeconds);
    }

    private SosAlertResponse notifyClosed(SosAlert sos, String outcome, boolean byAdmin) {
        String senderId = sos.getUser().getId();
        rateLimitService.recordCooldown(senderId, sos.getResolution());
        List<EmergencyContact> contacts = contactRepository.findByOwnerAndStatus(senderId,
                EEmergencyContactStatus.ACCEPTED);
        List<User> activeAdmins = admins();
        List<User> linkedContacts = appContacts(contacts);
        SosAlertResponse response = toResponse(sos, false);
        notifier.notifyResolved(response, sos.getUser(), outcome, byAdmin, activeAdmins, linkedContacts,
                watcherIds(senderId, activeAdmins, linkedContacts));
        return response;
    }

    private List<User> admins() {
        return userRepository.findByRole(ERole.admin).stream()
                .filter(a -> a.getStatus() == EUserStatus.active)
                .toList();
    }

    private static List<User> appContacts(List<EmergencyContact> contacts) {
        return contacts.stream()
                .filter(c -> c.getConsentChannel() == EEmergencyContactConsent.APP && c.getLinkedUser() != null)
                .map(EmergencyContact::getLinkedUser)
                .toList();
    }

    private Set<String> watcherIds(SosAlert sos) {
        List<User> linkedContacts = appContacts(
                contactRepository.findByOwnerAndStatus(sos.getUser().getId(), EEmergencyContactStatus.ACCEPTED));
        return watcherIds(sos.getUser().getId(), admins(), linkedContacts);
    }

    private static Set<String> watcherIds(String senderId, List<User> admins, List<User> appContacts) {
        Set<String> ids = new LinkedHashSet<>();
        ids.add(senderId);
        admins.forEach(a -> ids.add(a.getId()));
        appContacts.forEach(u -> ids.add(u.getId()));
        return ids;
    }

    private PageResponse<SosAlertResponse> toPageResponse(Page<SosAlert> result, int safePage, int safeSize) {
        return PageResponse.<SosAlertResponse>builder()
                .currentPage(safePage)
                .pageSize(safeSize)
                .totalPages(result.getTotalPages())
                .totalElements(result.getTotalElements())
                .content(result.getContent().stream().map(s -> toResponse(s, false)).toList())
                .build();
    }

    SosAlertResponse toResponse(SosAlert sos, boolean withTrack) {
        List<SosLocationPointResponse> track = withTrack
                ? pointRepository.findTop200BySosAlertIdOrderByRecordedAtDesc(sos.getId()).stream()
                        .map(p -> SosLocationPointResponse.builder()
                                .latitude(p.getLatitude())
                                .longitude(p.getLongitude())
                                .accuracy(p.getAccuracy())
                                .recordedAt(p.getRecordedAt())
                                .build())
                        .toList()
                : null;
        return toSummaryResponse(sos, track);
    }

    static SosAlertResponse toSummaryResponse(SosAlert sos, List<SosLocationPointResponse> track) {
        ESosVerificationStatus verification = effectiveVerification(sos);
        return SosAlertResponse.builder()
                .id(sos.getId())
                .status(sos.getStatus().name())
                .resolution(sos.getResolution() != null ? sos.getResolution().name() : null)
                .user(toUser(sos.getUser()))
                .latitude(sos.getLatitude())
                .longitude(sos.getLongitude())
                .accuracy(sos.getAccuracy())
                .lastLocationAt(sos.getLastLocationAt())
                .message(sos.getMessage())
                .notifiedContacts(sos.getNotifiedContacts())
                .acknowledgedBy(toUser(sos.getAcknowledgedBy()))
                .acknowledgedAt(sos.getAcknowledgedAt())
                .resolvedBy(toUser(sos.getResolvedBy()))
                .resolvedAt(sos.getResolvedAt())
                .resolutionNote(sos.getResolutionNote())
                .clientCloseReason(sos.getClientCloseReason() != null ? sos.getClientCloseReason().name() : null)
                .clientCloseNote(sos.getClientCloseNote())
                .verificationStatus(verification.name())
                .verifiedBy(toUser(sos.getVerifiedBy()))
                .verifiedAt(sos.getVerifiedAt())
                .verificationNote(sos.getVerificationNote())
                .createdAt(sos.getCreatedAt())
                .track(track)
                .build();
    }

    static ESosVerificationStatus effectiveVerification(SosAlert sos) {
        return effectiveVerification(sos.getVerificationStatus(), sos.getStatus(), sos.getResolution());
    }

    static ESosVerificationStatus effectiveVerification(
            ESosVerificationStatus verificationStatus, ESosStatus status, ESosResolution resolution) {
        if (verificationStatus != null) {
            return verificationStatus;
        }
        if (status == ESosStatus.RESOLVED) {
            if (resolution == ESosResolution.RESOLVED_BY_ADMIN) {
                return ESosVerificationStatus.REAL_SOS;
            }
            if (resolution == ESosResolution.FALSE_ALARM) {
                return ESosVerificationStatus.FALSE_ALARM;
            }
        }
        return ESosVerificationStatus.UNVERIFIED;
    }

    static SosUserResponse toUser(User user) {
        if (user == null) {
            return null;
        }
        String normalized = PhoneNumberUtils.normalizeVnMobile(user.getPhone());
        return SosUserResponse.builder()
                .id(user.getId())
                .fullName(SosNotifier.displayName(user))
                .avatarUrl(user.getAvatarUrl())
                .phone(normalized != null ? PhoneNumberUtils.toLocalFormat(normalized) : user.getPhone())
                .build();
    }

    static String trimToNull(String value) {
        return value == null || value.isBlank() ? null : value.trim();
    }
}

package com.vn.smart_space.service.sos;

import java.util.List;

import org.springframework.boot.ApplicationArguments;
import org.springframework.boot.ApplicationRunner;
import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.Transactional;

import com.vn.smart_space.consts.ESosResolution;
import com.vn.smart_space.consts.ESosStatus;
import com.vn.smart_space.consts.ESosVerificationStatus;
import com.vn.smart_space.model.SosAlert;
import com.vn.smart_space.repository.SosAlertRepository;

import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;

/**
 * Chuẩn hóa dữ liệu cũ trong sos_alerts (khi cột verification_status mới được thêm và đang NULL):
 * RESOLVED_BY_ADMIN -> REAL_SOS, FALSE_ALARM -> FALSE_ALARM, còn lại -> UNVERIFIED.
 */
@Slf4j
@Component
@RequiredArgsConstructor
public class SosVerificationBackfillRunner implements ApplicationRunner {

    private final SosAlertRepository sosAlertRepository;

    @Override
    @Transactional
    public void run(ApplicationArguments args) {
        List<SosAlert> legacy = sosAlertRepository.findByVerificationStatusIsNull();
        if (legacy.isEmpty()) {
            return;
        }
        for (SosAlert sos : legacy) {
            if (sos.getStatus() == ESosStatus.RESOLVED && sos.getResolution() == ESosResolution.RESOLVED_BY_ADMIN) {
                sos.setVerificationStatus(ESosVerificationStatus.REAL_SOS);
                sos.setVerifiedBy(sos.getResolvedBy());
                sos.setVerifiedAt(sos.getResolvedAt());
                sos.setVerificationNote(sos.getResolutionNote());
            } else if (sos.getStatus() == ESosStatus.RESOLVED && sos.getResolution() == ESosResolution.FALSE_ALARM) {
                sos.setVerificationStatus(ESosVerificationStatus.FALSE_ALARM);
                sos.setVerifiedBy(sos.getResolvedBy());
                sos.setVerifiedAt(sos.getResolvedAt());
                sos.setVerificationNote(sos.getResolutionNote());
            } else {
                sos.setVerificationStatus(ESosVerificationStatus.UNVERIFIED);
            }
        }
        sosAlertRepository.saveAll(legacy);
        log.info("[SOS] Backfilled verification_status for {} legacy SOS alert(s).", legacy.size());
    }
}

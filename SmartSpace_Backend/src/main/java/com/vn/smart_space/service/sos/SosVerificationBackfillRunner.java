package com.vn.smart_space.service.sos;

import org.springframework.boot.ApplicationArguments;
import org.springframework.boot.ApplicationRunner;
import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.Transactional;

import com.vn.smart_space.consts.ESosResolution;
import com.vn.smart_space.consts.ESosStatus;
import com.vn.smart_space.consts.ESosVerificationStatus;
import com.vn.smart_space.repository.SosAlertRepository;

import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;

/**
 * Chuẩn hóa dữ liệu cũ trong sos_alerts (khi cột verification_status mới được thêm và đang NULL)
 * bằng các câu UPDATE hàng loạt nguyên tử:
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
        int updated = 0;
        updated += sosAlertRepository.backfillVerificationForResolved(
                ESosVerificationStatus.REAL_SOS, ESosStatus.RESOLVED, ESosResolution.RESOLVED_BY_ADMIN);
        updated += sosAlertRepository.backfillVerificationForResolved(
                ESosVerificationStatus.FALSE_ALARM, ESosStatus.RESOLVED, ESosResolution.FALSE_ALARM);
        updated += sosAlertRepository.backfillRemainingUnverified(ESosVerificationStatus.UNVERIFIED);
        if (updated > 0) {
            log.info("[SOS] Backfilled verification_status for {} legacy SOS alert(s).", updated);
        }
    }
}

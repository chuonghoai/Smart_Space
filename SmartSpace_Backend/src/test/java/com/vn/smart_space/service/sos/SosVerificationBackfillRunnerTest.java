package com.vn.smart_space.service.sos;

import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.verifyNoMoreInteractions;
import static org.mockito.Mockito.when;

import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.boot.DefaultApplicationArguments;

import com.vn.smart_space.consts.ESosResolution;
import com.vn.smart_space.consts.ESosStatus;
import com.vn.smart_space.consts.ESosVerificationStatus;
import com.vn.smart_space.repository.SosAlertRepository;

@ExtendWith(MockitoExtension.class)
class SosVerificationBackfillRunnerTest {

    @Mock
    SosAlertRepository sosAlertRepository;

    @InjectMocks
    SosVerificationBackfillRunner runner;

    @Test
    void executesAtomicBulkUpdatesForLegacyNullVerificationRows() {
        when(sosAlertRepository.backfillVerificationForResolved(
                ESosVerificationStatus.REAL_SOS, ESosStatus.RESOLVED, ESosResolution.RESOLVED_BY_ADMIN))
                .thenReturn(2);
        when(sosAlertRepository.backfillVerificationForResolved(
                ESosVerificationStatus.FALSE_ALARM, ESosStatus.RESOLVED, ESosResolution.FALSE_ALARM))
                .thenReturn(1);
        when(sosAlertRepository.backfillRemainingUnverified(ESosVerificationStatus.UNVERIFIED))
                .thenReturn(3);

        runner.run(new DefaultApplicationArguments());

        verify(sosAlertRepository).backfillVerificationForResolved(
                ESosVerificationStatus.REAL_SOS, ESosStatus.RESOLVED, ESosResolution.RESOLVED_BY_ADMIN);
        verify(sosAlertRepository).backfillVerificationForResolved(
                ESosVerificationStatus.FALSE_ALARM, ESosStatus.RESOLVED, ESosResolution.FALSE_ALARM);
        verify(sosAlertRepository).backfillRemainingUnverified(ESosVerificationStatus.UNVERIFIED);
        verifyNoMoreInteractions(sosAlertRepository);
    }

    @Test
    void completesCleanlyWhenNoLegacyRowsNeedBackfill() {
        when(sosAlertRepository.backfillVerificationForResolved(
                ESosVerificationStatus.REAL_SOS, ESosStatus.RESOLVED, ESosResolution.RESOLVED_BY_ADMIN))
                .thenReturn(0);
        when(sosAlertRepository.backfillVerificationForResolved(
                ESosVerificationStatus.FALSE_ALARM, ESosStatus.RESOLVED, ESosResolution.FALSE_ALARM))
                .thenReturn(0);
        when(sosAlertRepository.backfillRemainingUnverified(ESosVerificationStatus.UNVERIFIED))
                .thenReturn(0);

        runner.run(new DefaultApplicationArguments());

        verify(sosAlertRepository).backfillVerificationForResolved(
                ESosVerificationStatus.REAL_SOS, ESosStatus.RESOLVED, ESosResolution.RESOLVED_BY_ADMIN);
        verify(sosAlertRepository).backfillVerificationForResolved(
                ESosVerificationStatus.FALSE_ALARM, ESosStatus.RESOLVED, ESosResolution.FALSE_ALARM);
        verify(sosAlertRepository).backfillRemainingUnverified(ESosVerificationStatus.UNVERIFIED);
        verifyNoMoreInteractions(sosAlertRepository);
    }
}

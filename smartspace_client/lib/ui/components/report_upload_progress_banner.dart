import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_shared/core/theme/app_semantic_colors.dart';
import 'package:smartspace_client/features/reports/services/report_background_upload_service.dart';
import 'package:smartspace_client/l10n/app_localizations.dart';
import 'package:smartspace_client/routes/router_path.dart';

/// In-app determinate progress banner for background incident report uploads (C3).
/// Renders nothing when [ReportUploadPhase.idle] so it never shifts Home layout.
class ReportUploadProgressBanner extends StatelessWidget {
  static const Key bannerKey = ValueKey('report_upload_progress_banner');
  static const Key progressBarKey = ValueKey('report_upload_linear_progress');
  static const Key dismissButtonKey = ValueKey('report_upload_dismiss_button');
  static const Key viewDetailButtonKey = ValueKey('report_upload_view_detail_button');

  final ReportBackgroundUploadService? service;
  final void Function(String reportId)? onViewReport;
  final EdgeInsetsGeometry margin;

  const ReportUploadProgressBanner({
    super.key,
    this.service,
    this.onViewReport,
    this.margin = const EdgeInsets.only(top: 12),
  });

  @override
  Widget build(BuildContext context) {
    final activeService = service ?? reportBackgroundUploadService;

    return ListenableBuilder(
      listenable: activeService,
      builder: (context, _) {
        if (!activeService.hasBanner) {
          return const SizedBox.shrink();
        }

        final theme = Theme.of(context);
        final cs = theme.colorScheme;
        final semantic = AppSemanticColors.of(context);
        final l10n = AppLocalizations.of(context)!;
        final isDark = theme.brightness == Brightness.dark;
        final phase = activeService.phase;

        final int percent = (activeService.progress.clamp(0.0, 1.0) * 100).round();

        final Color surfaceColor;
        final Color borderColor;
        final Color iconColor;
        final Color titleColor;
        final Color subtitleColor;
        final IconData leadingIcon;
        final String titleText;
        final String subtitleText;

        switch (phase) {
          case ReportUploadPhase.uploadingImages:
            surfaceColor = isDark
                ? cs.surfaceContainerHigh
                : cs.primaryContainer.withValues(alpha: 0.45);
            borderColor = cs.primary.withValues(alpha: 0.45);
            iconColor = cs.primary;
            titleColor = cs.onSurface;
            subtitleColor = cs.onSurfaceVariant;
            leadingIcon = Icons.cloud_upload_outlined;
            titleText = l10n.reportUploadInProgressTitle;
            subtitleText = activeService.totalSteps > 0
                ? l10n.reportUploadImagesSummary(
                    activeService.completedImages,
                    activeService.totalSteps,
                  )
                : l10n.reportUploadPreparing;
          case ReportUploadPhase.creatingReport:
            surfaceColor = isDark
                ? cs.surfaceContainerHigh
                : cs.primaryContainer.withValues(alpha: 0.45);
            borderColor = cs.primary.withValues(alpha: 0.45);
            iconColor = cs.primary;
            titleColor = cs.onSurface;
            subtitleColor = cs.onSurfaceVariant;
            leadingIcon = Icons.cloud_done_outlined;
            titleText = l10n.reportUploadInProgressTitle;
            subtitleText = l10n.creatingReportSystem;
          case ReportUploadPhase.success:
            surfaceColor = semantic.success.withValues(alpha: isDark ? 0.18 : 0.10);
            borderColor = semantic.success.withValues(alpha: 0.50);
            iconColor = semantic.success;
            titleColor = cs.onSurface;
            subtitleColor = cs.onSurfaceVariant;
            leadingIcon = Icons.check_circle_rounded;
            titleText = l10n.createReportSuccess;
            subtitleText = l10n.reportRecorded;
          case ReportUploadPhase.error:
            surfaceColor = cs.errorContainer;
            borderColor = cs.error.withValues(alpha: 0.55);
            iconColor = cs.onErrorContainer;
            titleColor = cs.onErrorContainer;
            subtitleColor = cs.onErrorContainer.withValues(alpha: 0.85);
            leadingIcon = Icons.error_outline_rounded;
            titleText = l10n.reportUploadFailedTitle;
            subtitleText = activeService.errorMessage ?? l10n.genericError;
          case ReportUploadPhase.idle:
            return const SizedBox.shrink();
        }

        final reportId = activeService.lastUploadedReport?.id;

        return Padding(
          padding: margin,
          child: Semantics(
            liveRegion: true,
            label: '$titleText $subtitleText',
            child: Container(
              key: bannerKey,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: surfaceColor,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: borderColor, width: 1.2),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Icon(leadingIcon, size: 22, color: iconColor),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              titleText,
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                                color: titleColor,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              subtitleText,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: subtitleColor,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      if (activeService.isUploading) ...[
                        const SizedBox(width: 8),
                        Text(
                          '$percent%',
                          style: theme.textTheme.labelLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: cs.primary,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ] else ...[
                        if (phase == ReportUploadPhase.success &&
                            reportId != null &&
                            reportId.isNotEmpty)
                          TextButton(
                            key: viewDetailButtonKey,
                            onPressed: () {
                              activeService.dismissBanner();
                              if (onViewReport != null) {
                                onViewReport!(reportId);
                              } else {
                                context.push(
                                  RouterPath.reportDetail
                                      .replaceAll(':id', reportId),
                                );
                              }
                            },
                            style: TextButton.styleFrom(
                              visualDensity: VisualDensity.compact,
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 8),
                            ),
                            child: Text(
                              l10n.viewDetail,
                              style: theme.textTheme.labelLarge?.copyWith(
                                color: cs.primary,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        IconButton(
                          key: dismissButtonKey,
                          tooltip: l10n.closeButton,
                          onPressed: activeService.dismissBanner,
                          visualDensity: VisualDensity.compact,
                          icon: Icon(
                            Icons.close_rounded,
                            size: 18,
                            color: titleColor,
                          ),
                        ),
                      ],
                    ],
                  ),
                  if (activeService.isUploading) ...[
                    const SizedBox(height: 10),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        key: progressBarKey,
                        value: activeService.progress.clamp(0.0, 1.0),
                        minHeight: 6,
                        backgroundColor:
                            cs.surfaceContainerHighest.withValues(alpha: 0.7),
                        valueColor: AlwaysStoppedAnimation<Color>(cs.primary),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

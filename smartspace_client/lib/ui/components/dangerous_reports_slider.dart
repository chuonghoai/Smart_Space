import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_shared/mobile_shared.dart';
import 'package:smartspace_client/features/reports/models/report_model.dart';
import 'package:smartspace_client/features/reports/utils/report_status_ext.dart';
import 'package:smartspace_client/l10n/app_localizations.dart';

class DangerousReportsSlider extends StatefulWidget {
  static const Key dangerBadgeKey = ValueKey('dangerous_slider_danger_badge');
  static const Key statusBadgeKey = ValueKey('dangerous_slider_status_badge');
  static const Key overdueBadgeKey = ValueKey('dangerous_slider_overdue_badge');
  static const Key titleKey = ValueKey('dangerous_slider_title');
  static const Key distanceKey = ValueKey('dangerous_slider_distance');
  static const Key paginationKey = ValueKey('dangerous_slider_pagination');

  final List<ReportModel> reports;

  const DangerousReportsSlider({super.key, required this.reports});

  @override
  State<DangerousReportsSlider> createState() => _DangerousReportsSliderState();
}

class _DangerousReportsSliderState extends State<DangerousReportsSlider> {
  late PageController _pageController;
  int _currentPage = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _currentPage = widget.reports.isNotEmpty ? widget.reports.length * 100 : 0;
    _pageController = PageController(initialPage: _currentPage);
    _startAutoPlay();
  }

  void _startAutoPlay() {
    _timer?.cancel();
    if (widget.reports.length > 1) {
      _timer = Timer.periodic(const Duration(seconds: 4), (timer) {
        if (_pageController.hasClients) {
          _pageController.nextPage(
            duration: const Duration(milliseconds: 500),
            curve: Curves.easeInOut,
          );
        }
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.reports.isEmpty) return const SizedBox.shrink();

    final theme = Theme.of(context);
    final hasPaginationDots = widget.reports.length > 1;
    final textScale = MediaQuery.textScalerOf(context).scale(1.0).clamp(1.0, 1.5);
    final sliderHeight = 154.0 + (textScale - 1.0) * 60.0;

    return MouseRegion(
      onEnter: (_) => _timer?.cancel(),
      onExit: (_) => _startAutoPlay(),
      child: Container(
        height: sliderHeight,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: theme.colorScheme.error.withValues(alpha: 0.4),
            width: 1.2,
          ),
          boxShadow: [
            BoxShadow(
              color: theme.colorScheme.error.withValues(alpha: 0.1),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(15),
          child: Stack(
            children: [
              PageView.builder(
                controller: _pageController,
                onPageChanged: (index) {
                  setState(() => _currentPage = index);
                },
                itemBuilder: (context, index) {
                  final report = widget.reports[index % widget.reports.length];
                  return _DangerousReportSlide(
                    report: report,
                    hasPaginationDots: hasPaginationDots,
                  );
                },
              ),

              // Pagination Dots
              if (hasPaginationDots)
                Positioned(
                  key: DangerousReportsSlider.paginationKey,
                  bottom: 8,
                  left: 0,
                  right: 0,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(widget.reports.length, (index) {
                      final isActive =
                          index == (_currentPage % widget.reports.length);
                      return AnimatedContainer(
                        duration: const Duration(milliseconds: 250),
                        margin: const EdgeInsets.symmetric(horizontal: 3),
                        width: isActive ? 20 : 6,
                        height: 5,
                        decoration: BoxDecoration(
                          color: isActive
                              ? Colors.white
                              : Colors.white.withValues(alpha: 0.4),
                          borderRadius: BorderRadius.circular(4),
                        ),
                      );
                    }),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DangerousReportSlide extends StatelessWidget {
  final ReportModel report;
  final bool hasPaginationDots;

  const _DangerousReportSlide({
    required this.report,
    required this.hasPaginationDots,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final semantic = AppSemanticColors.of(context);
    final l10n = AppLocalizations.of(context)!;
    final statusColor = report.status.getColor(context);
    final statusForeground =
        ThemeData.estimateBrightnessForColor(statusColor) == Brightness.light
            ? semantic.onWarning
            : Colors.white;

    return GestureDetector(
      onTap: () {
        context.push('/reports/${report.id}');
      },
      child: Container(
        decoration: BoxDecoration(
          color: cs.surfaceContainerHighest,
          image: report.imageUrl.isNotEmpty
              ? DecorationImage(
                  image: NetworkImage(report.imageUrl),
                  fit: BoxFit.cover,
                  onError: (_, _) {},
                )
              : null,
        ),
        child: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              stops: const [0.0, 0.42, 1.0],
              colors: [
                Colors.black.withValues(alpha: 0.38),
                Colors.black.withValues(alpha: 0.30),
                Colors.black.withValues(alpha: 0.88),
              ],
            ),
          ),
          padding: EdgeInsets.fromLTRB(
            12.0,
            10.0,
            12.0,
            hasPaginationDots ? 24.0 : 10.0,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              // Unified top badge row (Danger + Status + Overdue) — prevents overlap (C7)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Container(
                      key: DangerousReportsSlider.dangerBadgeKey,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: cs.error.withValues(alpha: 0.94),
                        borderRadius: BorderRadius.circular(7),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.25),
                            blurRadius: 4,
                            offset: const Offset(0, 1),
                          ),
                        ],
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.warning_amber_rounded,
                            size: 13,
                            color: cs.onError,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            l10n.dangerous,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: cs.onError,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 0.3,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      key: DangerousReportsSlider.statusBadgeKey,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: statusColor.withValues(alpha: 0.95),
                        borderRadius: BorderRadius.circular(7),
                      ),
                      child: Text(
                        report.status.getLocalizedText(l10n),
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: statusForeground,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    if (report.isOverdue)
                      Container(
                        key: DangerousReportsSlider.overdueBadgeKey,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: cs.errorContainer.withValues(alpha: 0.95),
                          borderRadius: BorderRadius.circular(7),
                          border: Border.all(
                            color: cs.error.withValues(alpha: 0.7),
                            width: 1,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.schedule_rounded,
                              size: 12,
                              color: cs.onErrorContainer,
                            ),
                            const SizedBox(width: 3),
                            Text(
                              l10n.deadlineOverdueBadge,
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: cs.onErrorContainer,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),

              // Bottom block: Report title + optional distance
              Flexible(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Flexible(
                      child: Text(
                        report.title,
                        key: DangerousReportsSlider.titleKey,
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          height: 1.22,
                          shadows: const [
                            Shadow(
                              color: Colors.black54,
                              blurRadius: 4,
                              offset: Offset(0, 1),
                            ),
                          ],
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (report.distanceInMeters != null) ...[
                      const SizedBox(height: 4),
                      Row(
                        key: DangerousReportsSlider.distanceKey,
                        children: [
                          const Icon(
                            Icons.near_me_outlined,
                            size: 13,
                            color: Colors.white70,
                          ),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              DistanceFormatter.format(
                                report.distanceInMeters!,
                                SharedLocalizations.of(context)!,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: Colors.white70,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

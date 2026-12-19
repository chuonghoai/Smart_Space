import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_shared/features/sos/models/sos_alert_model.dart';
import 'package:mobile_shared/util/location_service.dart';
import 'package:smartspace_admin/features/sos/application/sos_admin_providers.dart';
import 'package:smartspace_admin/l10n/app_localizations.dart';
import 'package:smartspace_admin/routes/router_path.dart';
import 'package:smartspace_admin/ui/screen/sos/sos_widgets.dart';
import 'package:smartspace_admin/ui/screen/sos/widgets/sos_mapbox_map.dart';

/// Màn hình bản đồ Mapbox độc lập cho tín hiệu SOS (R13/R14).
/// Hiển thị đồng thời tọa độ người gửi SOS và tọa độ hiện tại của Admin + nút chỉ đường Google Maps.
class SosMapScreen extends ConsumerStatefulWidget {
  final String sosId;
  final SosAlertModel? initialSos;

  const SosMapScreen({
    super.key,
    required this.sosId,
    this.initialSos,
  });

  @override
  ConsumerState<SosMapScreen> createState() => _SosMapScreenState();
}

class _SosMapScreenState extends ConsumerState<SosMapScreen> {
  Position? _adminPosition;
  bool _loadingAdminLocation = true;

  @override
  void initState() {
    super.initState();
    _fetchAdminLocation();
  }

  Future<void> _fetchAdminLocation() async {
    if (mounted) setState(() => _loadingAdminLocation = true);
    final pos = await locationService.getCurrentPosition();
    if (!mounted) return;
    setState(() {
      _adminPosition = pos;
      _loadingAdminLocation = false;
    });
  }

  String _formatDistance(double meters) {
    if (meters < 1000) return '${meters.round()} m';
    return '${(meters / 1000).toStringAsFixed(2)} km';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final async = ref.watch(sosDetailProvider(widget.sosId));
    final sos = async.valueOrNull ?? widget.initialSos;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          tooltip: MaterialLocalizations.of(context).backButtonTooltip,
          onPressed: () => context.canPop()
              ? context.pop()
              : context.go(RouterPath.sosDetailWithId(widget.sosId)),
        ),
        title: Text(
          sos != null && sos.user.fullName.isNotEmpty
              ? l10n.sosMapScreenTitleWithUser(sos.user.fullName)
              : l10n.sosMapScreenTitle,
        ),
        actions: [
          IconButton(
            tooltip: l10n.sosMapRefreshAdminLocation,
            onPressed: _loadingAdminLocation ? null : _fetchAdminLocation,
            icon: _loadingAdminLocation
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.my_location_rounded),
          ),
        ],
      ),
      body: sos == null
          ? async.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (_, _) => Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(l10n.sosLoadFailed, style: theme.textTheme.bodyLarge),
                    const SizedBox(height: 8),
                    TextButton(
                      onPressed: () =>
                          ref.invalidate(sosDetailProvider(widget.sosId)),
                      child: Text(l10n.retry),
                    ),
                  ],
                ),
              ),
              data: (_) => const SizedBox.shrink(),
            )
          : Column(
              children: [
                Expanded(
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: SosMapboxCard(
                          sos: sos,
                          height: null,
                          adminLatitude: _adminPosition?.latitude,
                          adminLongitude: _adminPosition?.longitude,
                          borderRadius: BorderRadius.zero,
                          showBorder: false,
                        ),
                      ),
                      // Chú thích 2 điểm tọa độ (User SOS & Admin)
                      Positioned(
                        top: 12,
                        left: 12,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: cs.surface.withValues(alpha: 0.94),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: cs.outlineVariant),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              _LegendRow(
                                color: cs.error,
                                label: l10n.sosMapLegendUser,
                              ),
                              const SizedBox(height: 4),
                              _LegendRow(
                                color: cs.primary,
                                label: l10n.sosMapLegendAdmin,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // Khung thông tin tọa độ & nút Chỉ đường Google Maps (R13)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                  decoration: BoxDecoration(
                    color: cs.surface,
                    border: Border(top: BorderSide(color: cs.outlineVariant)),
                  ),
                  child: SafeArea(
                    top: false,
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 760),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _CoordInfoRow(
                              dotColor: cs.error,
                              label: l10n.sosMapUserCoordsLabel,
                              value:
                                  '${sos.latitude.toStringAsFixed(6)}, ${sos.longitude.toStringAsFixed(6)}',
                            ),
                            const SizedBox(height: 6),
                            _CoordInfoRow(
                              dotColor: cs.primary,
                              label: l10n.sosMapAdminCoordsLabel,
                              value: _adminPosition != null
                                  ? '${_adminPosition!.latitude.toStringAsFixed(6)}, ${_adminPosition!.longitude.toStringAsFixed(6)}'
                                  : (_loadingAdminLocation
                                      ? l10n.sosMapFetchingAdminLocation
                                      : l10n.sosMapAdminLocationUnavailable),
                            ),
                            if (_adminPosition != null) ...[
                              const SizedBox(height: 6),
                              Text(
                                l10n.sosMapDistanceLabel(
                                  _formatDistance(
                                    locationService.calculateDistance(
                                      _adminPosition!.latitude,
                                      _adminPosition!.longitude,
                                      sos.latitude,
                                      sos.longitude,
                                    ),
                                  ),
                                ),
                                style: theme.textTheme.labelMedium?.copyWith(
                                  color: cs.primary,
                                  fontWeight: FontWeight.w700,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ],
                            const SizedBox(height: 12),
                            FilledButton.icon(
                              onPressed: () => openSosGoogleMapsDirections(
                                context,
                                destLat: sos.latitude,
                                destLng: sos.longitude,
                                originLat: _adminPosition?.latitude,
                                originLng: _adminPosition?.longitude,
                              ),
                              style: FilledButton.styleFrom(
                                minimumSize: const Size.fromHeight(48),
                              ),
                              icon: const Icon(Icons.directions_rounded),
                              label: Text(l10n.sosMapNavigateGoogleMaps),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}

class _LegendRow extends StatelessWidget {
  final Color color;
  final String label;

  const _LegendRow({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
            border: Border.all(
              color: theme.colorScheme.surface,
              width: 1.5,
            ),
          ),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: theme.textTheme.labelSmall?.copyWith(
            color: theme.colorScheme.onSurface,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

class _CoordInfoRow extends StatelessWidget {
  final Color dotColor;
  final String label;
  final String value;

  const _CoordInfoRow({
    required this.dotColor,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    return Row(
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
        ),
        const SizedBox(width: 8),
        Text(
          '$label:',
          style: theme.textTheme.bodySmall?.copyWith(
            color: cs.onSurfaceVariant,
          ),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: theme.textTheme.bodySmall?.copyWith(
              color: cs.onSurface,
              fontWeight: FontWeight.w600,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}

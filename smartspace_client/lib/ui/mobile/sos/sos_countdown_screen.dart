import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:smartspace_client/l10n/app_localizations.dart';
import 'package:smartspace_client/routes/router_path.dart';
import 'package:smartspace_client/ui/mobile/sos/sos_countdown_controller.dart';
import 'package:smartspace_client/ui/mobile/sos/widgets/sos_widgets.dart';

/// Đếm ngược 10 giây có nút Hủy gửi SOS lớn nổi bật; gửi xong thì chuyển sang màn SOS đang hoạt động.
class MobileSosCountdownScreen extends ConsumerStatefulWidget {
  const MobileSosCountdownScreen({super.key});

  @override
  ConsumerState<MobileSosCountdownScreen> createState() =>
      _MobileSosCountdownScreenState();
}

class _MobileSosCountdownScreenState
    extends ConsumerState<MobileSosCountdownScreen> {
  @override
  void initState() {
    super.initState();
    HapticFeedback.mediumImpact();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final state = ref.watch(sosCountdownControllerProvider);
    final controller = ref.read(sosCountdownControllerProvider.notifier);

    ref.listen(sosCountdownControllerProvider, (previous, next) {
      if (next.phase == SosCountdownPhase.sent) {
        final router = GoRouter.of(context);
        if (context.canPop()) context.pop();
        router.push(RouterPath.sosActive);
      }
    });

    final failed = state.phase == SosCountdownPhase.failed;
    final busy = state.phase == SosCountdownPhase.locating || state.phase == SosCountdownPhase.sending;

    return PopScope(
      canPop: !busy,
      child: Scaffold(
        backgroundColor: failed ? scheme.surface : scheme.errorContainer,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          foregroundColor: failed ? scheme.onSurface : scheme.onErrorContainer,
          automaticallyImplyLeading: !busy,
          centerTitle: true,
          title: Text(l10n.sosCountdownTitle),
        ),
        body: SafeArea(
          child: failed
              ? Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                  child: _Failure(state: state, controller: controller),
                )
              : SizedBox.expand(
                  child: Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 360),
                        child: _Progress(state: state, busy: busy),
                      ),
                    ),
                  ),
                ),
        ),
        bottomNavigationBar: busy
            ? null
            : SafeArea(
                minimum: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (state.phase == SosCountdownPhase.counting) ...[
                      FilledButton.icon(
                        key: const Key('sos_cancel_countdown_button'),
                        onPressed: () => context.pop(),
                        style: FilledButton.styleFrom(
                          minimumSize: const Size.fromHeight(56),
                          backgroundColor: scheme.surface,
                          foregroundColor: scheme.onSurface,
                          side: BorderSide(
                            color: scheme.onErrorContainer.withValues(alpha: 0.25),
                          ),
                          textStyle: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        icon: const Icon(Icons.close_rounded),
                        label: Text(l10n.sosCancelCountdown),
                      ),
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        key: const Key('sos_send_now_button'),
                        onPressed: controller.sendNow,
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size.fromHeight(52),
                          foregroundColor: scheme.onErrorContainer,
                          side: BorderSide(
                            color: scheme.onErrorContainer.withValues(alpha: 0.7),
                            width: 1.5,
                          ),
                          textStyle: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        icon: const Icon(Icons.sos_rounded),
                        label: Text(l10n.sosSendNow),
                      ),
                    ] else
                      OutlinedButton(
                        onPressed: () => context.pop(),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size.fromHeight(56),
                          foregroundColor: failed ? scheme.onSurface : scheme.onErrorContainer,
                          side: BorderSide(
                            color: failed ? scheme.outline : scheme.onErrorContainer,
                            width: 1.5,
                          ),
                          textStyle: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        child: Text(l10n.cancel),
                      ),
                  ],
                ),
              ),
      ),
    );
  }
}

class _Progress extends StatelessWidget {
  final SosCountdownState state;
  final bool busy;

  const _Progress({required this.state, required this.busy});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final label = switch (state.phase) {
      SosCountdownPhase.locating => l10n.sosLocating,
      SosCountdownPhase.sending || SosCountdownPhase.sent => l10n.sosSending,
      _ => l10n.sosCountdownMessage(state.secondsLeft),
    };

    return Column(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        SizedBox(
          width: 176,
          height: 176,
          child: Stack(
            alignment: Alignment.center,
            children: [
              SizedBox.expand(
                child: CircularProgressIndicator(
                  value: busy ? null : state.secondsLeft / SosCountdownController.seconds,
                  strokeWidth: 8,
                  strokeCap: StrokeCap.round,
                  color: scheme.onErrorContainer,
                  backgroundColor: scheme.onErrorContainer.withValues(alpha: 0.16),
                ),
              ),
              if (!busy)
                Text(
                  '${state.secondsLeft}',
                  style: theme.textTheme.displayLarge?.copyWith(
                    color: scheme.onErrorContainer,
                    fontWeight: FontWeight.w700,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                )
              else
                Icon(Icons.sos, size: 52, color: scheme.onErrorContainer),
            ],
          ),
        ),
        const SizedBox(height: 32),
        Semantics(
          liveRegion: true,
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: theme.textTheme.titleMedium?.copyWith(
              color: scheme.onErrorContainer,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        if (!busy) ...[
          const SizedBox(height: 10),
          Text(
            l10n.sosCountdownCancelHint,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: scheme.onErrorContainer.withValues(alpha: 0.85),
            ),
          ),
        ],
      ],
    );
  }
}

class _Failure extends StatelessWidget {
  final SosCountdownState state;
  final SosCountdownController controller;

  const _Failure({required this.state, required this.controller});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final message = switch (state.failure) {
      SosCountdownFailure.permissionDenied => l10n.sosLocationPermissionDenied,
      SosCountdownFailure.locationUnavailable => l10n.sosLocationUnavailable,
      _ => (state.serverMessage?.isNotEmpty ?? false) ? state.serverMessage! : l10n.sosSendFailed,
    };

    return ListView(
      children: [
        Semantics(
          liveRegion: true,
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: scheme.errorContainer,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: scheme.error.withValues(alpha: 0.4)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.info_outline_rounded, color: scheme.onErrorContainer, size: 22),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    message,
                    style: theme.textTheme.bodyLarge?.copyWith(
                      color: scheme.onErrorContainer,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: FilledButton(
                onPressed: controller.retry,
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                child: Text(l10n.retry),
              ),
            ),
            if (state.failure == SosCountdownFailure.permissionDenied) ...[
              const SizedBox(width: 12),
              Expanded(
                child: OutlinedButton(
                  onPressed: controller.openSettings,
                  style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                  child: Text(l10n.sosOpenSettings),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 32),
        Text(l10n.sosCallEmergency, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600)),
        const SizedBox(height: 12),
        const SosEmergencyNumbers(),
      ],
    );
  }
}

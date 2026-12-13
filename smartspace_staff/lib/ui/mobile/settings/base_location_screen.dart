import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:smartspace_staff/l10n/app_localizations.dart';
import 'package:smartspace_staff/ui/mobile/home/home_controller.dart';
import 'package:smartspace_staff/ui/mobile/settings/base_location_controller.dart';
import 'package:smartspace_staff/ui/mobile/settings/widgets/staff_base_location_picker_modal.dart';

class MobileBaseLocationScreen extends ConsumerStatefulWidget {
  final BaseLocationController? controller;

  const MobileBaseLocationScreen({super.key, this.controller});

  @override
  ConsumerState<MobileBaseLocationScreen> createState() =>
      _MobileBaseLocationScreenState();
}

class _MobileBaseLocationScreenState
    extends ConsumerState<MobileBaseLocationScreen> {
  final _formKey = GlobalKey<FormState>();
  final _baseAddressCtrl = TextEditingController();
  final _baseLatCtrl = TextEditingController();
  final _baseLngCtrl = TextEditingController();

  final _addressFocus = FocusNode();
  final _latFocus = FocusNode();
  final _lngFocus = FocusNode();

  late final BaseLocationController _controller;
  late final bool _ownsController;
  bool _clearBaseLocation = false;
  bool _hasUserEdited = false;

  @override
  void initState() {
    super.initState();
    _ownsController = widget.controller == null;
    _controller = widget.controller ?? BaseLocationController();
    _controller.addListener(_onControllerUpdated);
    _initData();
  }

  Future<void> _initData() async {
    await _controller.loadUser();
  }

  void _onControllerUpdated() {
    if (!mounted || _hasUserEdited) return;
    final user = _controller.user;
    if (user == null) return;
    final addr = user.baseAddress ?? '';
    final lat = user.baseLatitude?.toStringAsFixed(6) ?? '';
    final lng = user.baseLongitude?.toStringAsFixed(6) ?? '';
    if (_baseAddressCtrl.text != addr ||
        _baseLatCtrl.text != lat ||
        _baseLngCtrl.text != lng) {
      _baseAddressCtrl.text = addr;
      _baseLatCtrl.text = lat;
      _baseLngCtrl.text = lng;
    }
  }

  @override
  void dispose() {
    _controller.removeListener(_onControllerUpdated);
    if (_ownsController) {
      _controller.dispose();
    }
    _baseAddressCtrl.dispose();
    _baseLatCtrl.dispose();
    _baseLngCtrl.dispose();
    _addressFocus.dispose();
    _latFocus.dispose();
    _lngFocus.dispose();
    super.dispose();
  }

  OutlineInputBorder get _inputBorder =>
      OutlineInputBorder(borderRadius: BorderRadius.circular(8));

  Future<void> _openLocationPicker() async {
    final initLat = double.tryParse(_baseLatCtrl.text.trim());
    final initLng = double.tryParse(_baseLngCtrl.text.trim());
    final picked = await showStaffBaseLocationPickerModal(
      context,
      initialLat: initLat,
      initialLng: initLng,
    );
    if (picked == null || !mounted) return;
    setState(() {
      _hasUserEdited = true;
      _clearBaseLocation = false;
      _baseLatCtrl.text = picked.lat.toStringAsFixed(6);
      _baseLngCtrl.text = picked.lng.toStringAsFixed(6);
    });
  }

  Future<void> _useCurrentGps(AppLocalizations l10n) async {
    final pos = await _controller.fetchCurrentGps();
    if (!mounted) return;
    if (pos == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.staffLocationGpsFailed)),
      );
      return;
    }
    setState(() {
      _hasUserEdited = true;
      _clearBaseLocation = false;
      _baseLatCtrl.text = pos.latitude.toStringAsFixed(6);
      _baseLngCtrl.text = pos.longitude.toStringAsFixed(6);
    });
  }

  void _clearLocation() {
    setState(() {
      _hasUserEdited = true;
      _clearBaseLocation = true;
      _baseAddressCtrl.clear();
      _baseLatCtrl.clear();
      _baseLngCtrl.clear();
    });
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final l10n = AppLocalizations.of(context)!;

    final baseLat = double.tryParse(_baseLatCtrl.text.trim());
    final baseLng = double.tryParse(_baseLngCtrl.text.trim());
    final baseAddress = _baseAddressCtrl.text.trim();

    final response = await _controller.saveBaseLocation(
      baseLatitude: _clearBaseLocation ? null : baseLat,
      baseLongitude: _clearBaseLocation ? null : baseLng,
      baseAddress: _clearBaseLocation
          ? null
          : (baseAddress.isEmpty ? null : baseAddress),
      clearBaseLocation: _clearBaseLocation,
    );

    if (!mounted) return;
    if (response.success && response.data != null) {
      await ref.read(homeControllerProvider.notifier).refreshUser();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.staffLocationUpdateSuccess)),
      );
      if (context.canPop()) {
        context.pop(true);
      }
    } else {
      final msg = response.message.isNotEmpty
          ? response.message
          : l10n.staffLocationUpdateFailed;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.staffBaseLocationScreenTitle),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () {
            if (context.canPop()) context.pop();
          },
        ),
      ),
      body: ListenableBuilder(
        listenable: _controller,
        builder: (context, _) {
          final isBusy = _controller.isSaving;
          final hasAnyLocation =
              _baseAddressCtrl.text.trim().isNotEmpty ||
              _baseLatCtrl.text.trim().isNotEmpty ||
              _baseLngCtrl.text.trim().isNotEmpty ||
              (_controller.user?.hasBaseLocation == true && !_clearBaseLocation);

          return Column(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.staffBaseLocationScreenDesc,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: cs.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 16),

                        if (_controller.error != null) ...[
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: cs.errorContainer,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              _controller.error!,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: cs.onErrorContainer,
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                        ],

                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: cs.surfaceContainerLow,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: theme.dividerColor),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(
                                    Icons.location_on_outlined,
                                    size: 18,
                                    color: cs.primary,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      l10n.staffBaseLocationScreenTitle,
                                      style: theme.textTheme.titleSmall
                                          ?.copyWith(
                                            fontWeight: FontWeight.w700,
                                            color: cs.onSurface,
                                          ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 14),
                              TextFormField(
                                controller: _baseAddressCtrl,
                                focusNode: _addressFocus,
                                maxLength: 255,
                                textInputAction: TextInputAction.next,
                                onFieldSubmitted: (_) =>
                                    _latFocus.requestFocus(),
                                onChanged: (_) {
                                  _hasUserEdited = true;
                                  if (_clearBaseLocation) {
                                    setState(() => _clearBaseLocation = false);
                                  }
                                },
                                decoration: InputDecoration(
                                  labelText: l10n.staffBaseAddressLabel,
                                  hintText: l10n.staffBaseAddressHint,
                                  prefixIcon: const Icon(Icons.place_outlined),
                                  border: _inputBorder,
                                  filled: true,
                                  fillColor: cs.surface,
                                  counterText: '',
                                ),
                              ),
                              const SizedBox(height: 12),
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    child: TextFormField(
                                      controller: _baseLatCtrl,
                                      focusNode: _latFocus,
                                      textInputAction: TextInputAction.next,
                                      onFieldSubmitted: (_) =>
                                          _lngFocus.requestFocus(),
                                      keyboardType:
                                          const TextInputType.numberWithOptions(
                                            decimal: true,
                                            signed: true,
                                          ),
                                      style: theme.textTheme.bodyMedium
                                          ?.copyWith(
                                            fontFeatures: const [
                                              FontFeature.tabularFigures(),
                                            ],
                                          ),
                                      onChanged: (_) {
                                        _hasUserEdited = true;
                                        if (_clearBaseLocation) {
                                          setState(
                                            () => _clearBaseLocation = false,
                                          );
                                        }
                                      },
                                      decoration: InputDecoration(
                                        labelText: l10n.staffBaseLatitudeLabel,
                                        prefixIcon: const Icon(
                                          Icons.explore_outlined,
                                        ),
                                        border: _inputBorder,
                                        filled: true,
                                        fillColor: cs.surface,
                                      ),
                                      validator: (v) {
                                        final latText = v?.trim() ?? '';
                                        final lngText = _baseLngCtrl.text.trim();
                                        if (latText.isEmpty && lngText.isEmpty) {
                                          return _clearBaseLocation
                                              ? null
                                              : l10n.staffLocationRequiredToSave;
                                        }
                                        if (latText.isEmpty) {
                                          return l10n.staffLocationPairRequired;
                                        }
                                        final parsed = double.tryParse(latText);
                                        if (parsed == null ||
                                            parsed < -90 ||
                                            parsed > 90) {
                                          return l10n.staffLocationInvalidLat;
                                        }
                                        return null;
                                      },
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: TextFormField(
                                      controller: _baseLngCtrl,
                                      focusNode: _lngFocus,
                                      textInputAction: TextInputAction.done,
                                      onFieldSubmitted: (_) => _submit(),
                                      keyboardType:
                                          const TextInputType.numberWithOptions(
                                            decimal: true,
                                            signed: true,
                                          ),
                                      style: theme.textTheme.bodyMedium
                                          ?.copyWith(
                                            fontFeatures: const [
                                              FontFeature.tabularFigures(),
                                            ],
                                          ),
                                      onChanged: (_) {
                                        _hasUserEdited = true;
                                        if (_clearBaseLocation) {
                                          setState(
                                            () => _clearBaseLocation = false,
                                          );
                                        }
                                      },
                                      decoration: InputDecoration(
                                        labelText: l10n.staffBaseLongitudeLabel,
                                        prefixIcon: const Icon(
                                          Icons.explore_outlined,
                                        ),
                                        border: _inputBorder,
                                        filled: true,
                                        fillColor: cs.surface,
                                      ),
                                      validator: (v) {
                                        final lngText = v?.trim() ?? '';
                                        final latText = _baseLatCtrl.text.trim();
                                        if (lngText.isEmpty && latText.isEmpty) {
                                          return _clearBaseLocation
                                              ? null
                                              : l10n.staffLocationRequiredToSave;
                                        }
                                        if (lngText.isEmpty) {
                                          return l10n.staffLocationPairRequired;
                                        }
                                        final parsed = double.tryParse(lngText);
                                        if (parsed == null ||
                                            parsed < -180 ||
                                            parsed > 180) {
                                          return l10n.staffLocationInvalidLng;
                                        }
                                        return null;
                                      },
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  FilledButton.tonalIcon(
                                    onPressed:
                                        isBusy ? null : _openLocationPicker,
                                    icon: const Icon(
                                      Icons.map_outlined,
                                      size: 18,
                                    ),
                                    label: Text(l10n.staffPickLocationOnMap),
                                    style: FilledButton.styleFrom(
                                      minimumSize: const Size(0, 48),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                    ),
                                  ),
                                  OutlinedButton.icon(
                                    onPressed:
                                        (isBusy || _controller.isGettingGps)
                                            ? null
                                            : () => _useCurrentGps(l10n),
                                    icon: _controller.isGettingGps
                                        ? const SizedBox(
                                            width: 16,
                                            height: 16,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                            ),
                                          )
                                        : const Icon(
                                            Icons.my_location_outlined,
                                            size: 18,
                                          ),
                                    label: Text(l10n.staffUseCurrentGps),
                                    style: OutlinedButton.styleFrom(
                                      minimumSize: const Size(0, 48),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                    ),
                                  ),
                                  if (hasAnyLocation)
                                    OutlinedButton.icon(
                                      onPressed: isBusy ? null : _clearLocation,
                                      icon: Icon(
                                        Icons.clear,
                                        size: 18,
                                        color: cs.error,
                                      ),
                                      label: Text(
                                        l10n.staffClearLocation,
                                        style: TextStyle(color: cs.error),
                                      ),
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor: cs.error,
                                        side: BorderSide(color: cs.error),
                                        minimumSize: const Size(0, 48),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(8),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              SafeArea(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: isBusy
                              ? null
                              : () {
                                  if (context.canPop()) context.pop();
                                },
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size.fromHeight(48),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                          child: Text(l10n.cancel),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: FilledButton(
                          onPressed: isBusy ? null : _submit,
                          style: FilledButton.styleFrom(
                            minimumSize: const Size.fromHeight(48),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                          child: isBusy
                              ? SizedBox(
                                  width: 22,
                                  height: 22,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: cs.onPrimary,
                                  ),
                                )
                              : Text(
                                  l10n.confirm,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

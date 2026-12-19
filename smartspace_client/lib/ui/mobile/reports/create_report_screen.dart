import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:latlong2/latlong.dart';
import 'package:mobile_shared/core/localization/locale_provider.dart';
import 'package:mobile_shared/mobile_shared.dart';
import 'package:smartspace_client/features/reports/models/report_category_model.dart';
import 'package:smartspace_client/features/reports/models/report_detail_model.dart';
import 'package:smartspace_client/features/reports/providers/report_providers.dart';
import 'package:smartspace_client/l10n/app_localizations.dart';
import 'package:smartspace_client/ui/mobile/reports/create_report_controller.dart';

class CreateReportScreen extends ConsumerStatefulWidget {
  final ReportDetailModel? reportToEdit;

  const CreateReportScreen({super.key, this.reportToEdit});

  @override
  ConsumerState<CreateReportScreen> createState() => _CreateReportScreenState();
}

class _CreateReportScreenState extends ConsumerState<CreateReportScreen> {
  @override
  void initState() {
    super.initState();
    if (widget.reportToEdit != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        ref.read(createReportControllerProvider).initForEdit(widget.reportToEdit!);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context)!;
    final isEditing = widget.reportToEdit != null;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          isEditing ? l10n.editReportTitle : l10n.createReportTitle,
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      body: _CreateReportForm(reportToEdit: widget.reportToEdit),
    );
  }
}

class _CreateReportForm extends ConsumerWidget {
  final ReportDetailModel? reportToEdit;

  const _CreateReportForm({this.reportToEdit});

  void _showImageSourceActionSheet(
    BuildContext context,
    CreateReportController controller,
  ) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);

    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Wrap(
            children: <Widget>[
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: Text(
                  l10n.pickImage,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
              ListTile(
                leading: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primary.withValues(alpha: 0.1),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.photo_library_outlined,
                    color: theme.colorScheme.primary,
                  ),
                ),
                title: Text(l10n.pickImage),
                onTap: () {
                  controller.pickImage(ImageSource.gallery, context);
                  Navigator.of(context).pop();
                },
              ),
              ListTile(
                leading: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primary.withValues(alpha: 0.1),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.photo_camera_outlined,
                    color: theme.colorScheme.primary,
                  ),
                ),
                title: Text(l10n.takePhoto),
                onTap: () {
                  controller.pickImage(ImageSource.camera, context);
                  Navigator.of(context).pop();
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCategorySelector(
    BuildContext context,
    WidgetRef ref,
    CreateReportController controller,
    AsyncValue<List<ReportCategoryModel>> categoriesAsync,
    AppLocalizations l10n,
    ThemeData theme,
  ) {
    final locale = Localizations.localeOf(context);
    final cs = theme.colorScheme;

    return categoriesAsync.when(
      loading: () => const Padding(
        padding: EdgeInsets.symmetric(vertical: 8),
        child: LinearProgressIndicator(),
      ),
      error: (_, _) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: cs.errorContainer.withValues(alpha: 0.4),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          children: [
            Icon(Icons.error_outline, size: 18, color: cs.error),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                l10n.reportCategoryLoadError,
                style: theme.textTheme.bodySmall?.copyWith(color: cs.error),
              ),
            ),
            TextButton(
              onPressed: () => ref.invalidate(reportCategoriesProvider),
              child: Text(l10n.retry),
            ),
          ],
        ),
      ),
      data: (categories) {
        if (categories.isEmpty) {
          return Text(
            l10n.reportCategoryEmpty,
            style: theme.textTheme.bodySmall?.copyWith(
              color: cs.onSurfaceVariant,
            ),
          );
        }
        final selectedCategory = categories
            .where((c) => c.id == controller.selectedCategoryId)
            .firstOrNull;

        return DropdownButtonFormField<String>(
          key: ValueKey(selectedCategory?.id),
          initialValue: selectedCategory?.id,
          isExpanded: true,
          menuMaxHeight: 320,
          hint: Text(l10n.reportCategoryHint),
          decoration: InputDecoration(
            labelText: '${l10n.reportCategoryLabel} *',
            errorText: controller.categoryError,
            prefixIcon: Icon(
              selectedCategory != null
                  ? ReportCategoryHelper.iconFor(selectedCategory.iconKey)
                  : Icons.category_outlined,
            ),
          ),
          items: [
            for (final category in categories)
              DropdownMenuItem<String>(
                value: category.id,
                child: Row(
                  children: [
                    Icon(
                      ReportCategoryHelper.iconFor(category.iconKey),
                      size: 18,
                      color: cs.primary,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        category.localizedName(locale),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
          ],
          selectedItemBuilder: (context) => [
            for (final category in categories)
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: Text(
                  category.localizedName(locale),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
          ],
          onChanged: (val) => controller.setCategoryId(val),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controller = ref.watch(createReportControllerProvider);
    final categoriesAsync = ref.watch(reportCategoriesProvider);
    final hasLoadedCategories =
        (categoriesAsync.valueOrNull?.isNotEmpty ?? false);
    final requireCategory = !controller.isEditing && hasLoadedCategories;
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Section 1: Thông tin phản ánh (General info)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: theme.colorScheme.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: theme.colorScheme.outlineVariant.withValues(alpha: 0.45),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.edit_note_rounded,
                      size: 20,
                      color: theme.colorScheme.primary,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      l10n.reportDetails,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: theme.colorScheme.primary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                // Category Selector
                _buildCategorySelector(
                  context,
                  ref,
                  controller,
                  categoriesAsync,
                  l10n,
                  theme,
                ),
                const SizedBox(height: 14),

                // Title
                TextField(
                  controller: controller.titleController,
                  textInputAction: TextInputAction.next,
                  decoration: InputDecoration(
                    labelText: l10n.reportTitleLabel,
                    errorText: controller.titleError,
                    prefixIcon: const Icon(Icons.title_rounded),
                  ),
                ),
                const SizedBox(height: 14),

                // Description
                TextField(
                  controller: controller.descriptionController,
                  maxLines: 3,
                  textInputAction: TextInputAction.newline,
                  decoration: InputDecoration(
                    labelText: l10n.reportDescLabel,
                    errorText: controller.descError,
                    prefixIcon: const Icon(Icons.description_outlined),
                    alignLabelWithHint: true,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Section 2: Địa điểm & Bản đồ (Location & Map)
          Material(
            color: theme.colorScheme.surface,
            clipBehavior: Clip.antiAlias,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(
                color: theme.colorScheme.outlineVariant.withValues(alpha: 0.45),
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                Row(
                  children: [
                    Icon(
                      Icons.place_outlined,
                      size: 20,
                      color: theme.colorScheme.primary,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      l10n.locationSection,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: theme.colorScheme.primary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                // Address (prefilled from resident profile / saved apartment address — C6)
                TextField(
                  key: const ValueKey('create_report_address_field'),
                  controller: controller.addressController,
                  textInputAction: TextInputAction.next,
                  decoration: InputDecoration(
                    labelText: l10n.reportAddressLabel,
                    hintText: l10n.reportAddressHint,
                    helperText: controller.isAddressPrefilled
                        ? l10n.reportAddressPrefilledHelper
                        : null,
                    helperMaxLines: 2,
                    prefixIcon: const Icon(Icons.location_on_outlined),
                    suffixIcon: controller.addressController.text.isNotEmpty
                        ? IconButton(
                            key: const ValueKey('clear_report_address_button'),
                            tooltip: l10n.clearAddressTooltip,
                            icon: const Icon(Icons.close_rounded, size: 18),
                            onPressed: controller.clearAddress,
                          )
                        : null,
                  ),
                ),
                if (!controller.isEditing &&
                    controller.suggestedAddresses.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text(
                    l10n.reportRecentAddressesLabel,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: controller.suggestedAddresses.map((addr) {
                      final isSelected =
                          controller.addressController.text.trim().toLowerCase() ==
                              addr.toLowerCase();
                      return ChoiceChip(
                        label: Text(
                          addr,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        selected: isSelected,
                        selectedColor: theme.colorScheme.primaryContainer,
                        backgroundColor: theme.colorScheme.surfaceContainerLow,
                        side: BorderSide(
                          color: isSelected
                              ? theme.colorScheme.primary
                              : theme.colorScheme.outlineVariant,
                        ),
                        labelStyle: theme.textTheme.labelMedium?.copyWith(
                          color: isSelected
                              ? theme.colorScheme.onPrimaryContainer
                              : theme.colorScheme.onSurface,
                          fontWeight:
                              isSelected ? FontWeight.w700 : FontWeight.w500,
                        ),
                        onSelected: (_) =>
                            controller.selectSuggestedAddress(addr),
                      );
                    }).toList(),
                  ),
                ],
                if (!controller.isEditing) ...[
                  const SizedBox(height: 4),
                  CheckboxListTile(
                    key: const ValueKey('save_default_address_checkbox'),
                    value: controller.saveAsDefaultAddress,
                    onChanged: (val) =>
                        controller.setSaveAsDefaultAddress(val ?? false),
                    title: Text(
                      l10n.reportSaveDefaultAddress,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    controlAffinity: ListTileControlAffinity.leading,
                    visualDensity: VisualDensity.compact,
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                  ),
                ],
                const SizedBox(height: 10),

                // Location Description
                TextField(
                  controller: controller.locationDescController,
                  textInputAction: TextInputAction.done,
                  decoration: InputDecoration(
                    labelText: l10n.reportLocationDescLabel,
                    prefixIcon: const Icon(Icons.edit_location_alt_outlined),
                  ),
                ),
                const SizedBox(height: 14),

                // Lat / Long
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: controller.latController,
                        textInputAction: TextInputAction.next,
                        decoration: InputDecoration(
                          labelText: (SharedLocalizations.of(context) ??
                                  lookupSharedLocalizations(
                                      localeProvider.locale))
                              .latitudeLabel,
                          prefixIcon: const Icon(Icons.explore_outlined, size: 20),
                        ),
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                          signed: true,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: controller.lngController,
                        textInputAction: TextInputAction.done,
                        decoration: InputDecoration(
                          labelText: (SharedLocalizations.of(context) ??
                                  lookupSharedLocalizations(
                                      localeProvider.locale))
                              .longitudeLabel,
                          prefixIcon: const Icon(Icons.explore_outlined, size: 20),
                        ),
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                          signed: true,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                // Map
                Container(
                  height: 200,
                  decoration: BoxDecoration(
                    border: Border.all(
                      color: theme.colorScheme.outlineVariant
                          .withValues(alpha: 0.5),
                    ),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  clipBehavior: Clip.hardEdge,
                  child: controller.isLoadingLocation
                      ? const Center(child: CircularProgressIndicator())
                      : (controller.latitude != null &&
                              controller.longitude != null)
                          ? FlutterMap(
                              options: MapOptions(
                                initialCenter: LatLng(
                                  controller.latitude!,
                                  controller.longitude!,
                                ),
                                initialZoom: 15.0,
                                onTap: (tapPosition, point) {
                                  controller.setLocation(
                                    point.latitude,
                                    point.longitude,
                                  );
                                },
                              ),
                              children: [
                                TileLayer(
                                  urlTemplate:
                                      'https://mt1.google.com/vt/lyrs=m&x={x}&y={y}&z={z}',
                                ),
                                MarkerLayer(
                                  markers: [
                                    Marker(
                                      point: LatLng(
                                        controller.latitude!,
                                        controller.longitude!,
                                      ),
                                      width: 40,
                                      height: 40,
                                      child: const Icon(
                                        Icons.location_on,
                                        color: Colors.red,
                                        size: 40,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            )
                          : Center(child: Text(l10n.reloadLocation)),
                ),
                const SizedBox(height: 10),

                // Reload Location Button
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: controller.reloadLocation,
                    icon: const Icon(Icons.my_location, size: 18),
                    label: Text(l10n.reloadLocation),
                    style: OutlinedButton.styleFrom(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                      side: BorderSide(
                        color: theme.colorScheme.outlineVariant
                            .withValues(alpha: 0.6),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            ),
          ),
          const SizedBox(height: 16),

          // Section 3: Hình ảnh đính kèm (Images)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: theme.colorScheme.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: theme.colorScheme.outlineVariant.withValues(alpha: 0.45),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.photo_library_outlined,
                          size: 20,
                          color: theme.colorScheme.primary,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          l10n.pickImage,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.bold,
                            color: theme.colorScheme.primary,
                          ),
                        ),
                      ],
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.primary.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        '${controller.totalImagesCount}/10',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: theme.colorScheme.primary,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    // Existing images (from backend)
                    for (int i = 0; i < controller.existingImageUrls.length; i++)
                      Stack(
                        children: [
                          Container(
                            width: 90,
                            height: 90,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: theme.colorScheme.outlineVariant
                                    .withValues(alpha: 0.5),
                              ),
                              image: DecorationImage(
                                image: NetworkImage(controller.existingImageUrls[i]),
                                fit: BoxFit.cover,
                              ),
                            ),
                          ),
                          Positioned(
                            top: 4,
                            right: 4,
                            child: GestureDetector(
                              onTap: () => controller.removeExistingImage(i),
                              child: Container(
                                padding: const EdgeInsets.all(3),
                                decoration: BoxDecoration(
                                  color: Colors.black.withValues(alpha: 0.65),
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Icons.close_rounded,
                                  color: Colors.white,
                                  size: 14,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),

                    // Newly picked local images
                    for (int i = 0; i < controller.images.length; i++)
                      Stack(
                        children: [
                          Container(
                            width: 90,
                            height: 90,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: theme.colorScheme.outlineVariant
                                    .withValues(alpha: 0.5),
                              ),
                              image: DecorationImage(
                                image: MemoryImage(controller.images[i]),
                                fit: BoxFit.cover,
                              ),
                            ),
                          ),
                          Positioned(
                            top: 4,
                            right: 4,
                            child: GestureDetector(
                              onTap: () => controller.removeImage(i),
                              child: Container(
                                padding: const EdgeInsets.all(3),
                                decoration: BoxDecoration(
                                  color: Colors.black.withValues(alpha: 0.65),
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Icons.close_rounded,
                                  color: Colors.white,
                                  size: 14,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    if (controller.totalImagesCount < 10)
                      InkWell(
                        onTap: () =>
                            _showImageSourceActionSheet(context, controller),
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          width: 90,
                          height: 90,
                          decoration: BoxDecoration(
                            color: theme.colorScheme.primary
                                .withValues(alpha: 0.05),
                            border: Border.all(
                              color: theme.colorScheme.primary
                                  .withValues(alpha: 0.35),
                              width: 1.2,
                            ),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.add_photo_alternate_outlined,
                                size: 28,
                                color: theme.colorScheme.primary,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '${controller.totalImagesCount}/10',
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: theme.colorScheme.primary,
                                  fontSize: 10,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Section 4: Tùy chọn ẩn danh (Anonymous Option)
          Material(
            color: theme.colorScheme.surface,
            clipBehavior: Clip.antiAlias,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(
                color: theme.colorScheme.outlineVariant.withValues(alpha: 0.45),
              ),
            ),
            child: CheckboxListTile(
              secondary: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: theme.colorScheme.primary.withValues(alpha: 0.08),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.shield_outlined,
                  size: 20,
                  color: theme.colorScheme.primary,
                ),
              ),
              title: Text(
                l10n.reportAnonymous,
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              value: controller.isAnonymous,
              onChanged: (val) => controller.setIsAnonymous(val ?? false),
              controlAffinity: ListTileControlAffinity.trailing,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 2,
              ),
            ),
          ),
          const SizedBox(height: 24),

          // Submit button
          if (controller.isEditing)
            FilledButton.icon(
              onPressed: controller.isSubmittingEdit
                  ? null
                  : () async {
                      if (!controller.validate(
                        context,
                        requireCategory: requireCategory,
                      )) {
                        return;
                      }
                      showDialog(
                        context: context,
                        barrierDismissible: false,
                        builder: (ctx) => AlertDialog(
                          content: ListenableBuilder(
                            listenable: controller,
                            builder: (dialogCtx, _) {
                              final dialogTheme = Theme.of(dialogCtx);
                              final progress =
                                  controller.editUploadProgress.clamp(0.0, 1.0);
                              final percent = (progress * 100).round();
                              final statusText = controller.editTotalNewImages > 0 &&
                                      progress < 0.92
                                  ? l10n.reportUploadImagesSummary(
                                      controller.editUploadedImagesCount,
                                      controller.editTotalNewImages,
                                    )
                                  : l10n.uploadingReport;
                              return Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Expanded(
                                        child: Text(
                                          statusText,
                                          style: dialogTheme
                                              .textTheme.bodyMedium
                                              ?.copyWith(
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        '$percent%',
                                        style: dialogTheme.textTheme.labelLarge
                                            ?.copyWith(
                                          color:
                                              dialogTheme.colorScheme.primary,
                                          fontWeight: FontWeight.w700,
                                          fontFeatures: const [
                                            FontFeature.tabularFigures(),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 12),
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(4),
                                    child: LinearProgressIndicator(
                                      value: progress,
                                      minHeight: 6,
                                    ),
                                  ),
                                ],
                              );
                            },
                          ),
                        ),
                      );

                      final success = await controller.submitEdit(
                        context,
                        requireCategory: requireCategory,
                        onSuccess: (updatedReport) {
                          ref.read(reportsProvider.notifier).refreshAll();
                        },
                      );

                      if (context.mounted) {
                        Navigator.of(context).pop(); // pop dialog
                        if (success) {
                          Navigator.of(context).pop(true); // pop screen returning true
                        }
                      }
                    },
              icon: const Icon(Icons.save_rounded, size: 18),
              label: Text(
                l10n.saveChanges,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(52),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            )
          else
            FilledButton.icon(
              onPressed: () {
                final reportsNotifier = ref.read(reportsProvider.notifier);
                controller.submit(
                  context,
                  requireCategory: requireCategory,
                  onSuccess: (report) {
                    reportsNotifier.addNewReport(report);
                  },
                );
              },
              icon: const Icon(Icons.send_rounded, size: 18),
              label: Text(
                l10n.submitReport,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(52),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}

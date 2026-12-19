import 'dart:async';
import 'dart:typed_data';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:geolocator/geolocator.dart';
import 'dart:ui' as ui;
import 'package:mobile_shared/core/auth/models/user_model.dart';
import 'package:mobile_shared/core/auth/user_storage_service.dart';
import 'package:smartspace_client/features/reports/models/report_detail_model.dart';
import 'package:smartspace_client/features/reports/models/report_dto.dart';
import 'package:smartspace_client/features/reports/models/report_model.dart';
import 'package:smartspace_client/features/reports/services/report_background_upload_service.dart';
import 'package:smartspace_client/features/reports/services/report_service.dart';
import 'package:smartspace_client/features/reports/services/resident_address_storage.dart';
import 'package:smartspace_client/l10n/app_localizations.dart';

class CreateReportController extends ChangeNotifier {
  static const int maxImages = 10;
  static const double imageMaxDimension = 1600;
  static const int imageUploadQuality = 78;

  final ImagePicker _imagePicker;
  final ReportUploadMediaFn? _uploadMediaFn;
  final ReportBackgroundUploadService _uploadService;
  final ResidentAddressStorage _addressStorage;
  final Future<UserModel?> Function() _getUserFn;

  final titleController = TextEditingController();
  final descriptionController = TextEditingController();
  final addressController = TextEditingController();
  final locationDescController = TextEditingController();
  final latController = TextEditingController();
  final lngController = TextEditingController();

  ReportDetailModel? _reportToEdit;
  ReportDetailModel? get reportToEdit => _reportToEdit;
  bool get isEditing => _reportToEdit != null;

  final List<String> _existingImageUrls = [];
  List<String> get existingImageUrls => _existingImageUrls;

  final List<Uint8List> _images = [];
  List<Uint8List> get images => _images;

  int get totalImagesCount => _existingImageUrls.length + _images.length;

  bool _isAnonymous = false;
  bool get isAnonymous => _isAnonymous;

  double? _latitude;
  double? get latitude => _latitude;

  double? _longitude;
  double? get longitude => _longitude;

  bool _isLoadingLocation = false;
  bool get isLoadingLocation => _isLoadingLocation;

  bool _isSubmittingEdit = false;
  bool get isSubmittingEdit => _isSubmittingEdit;

  double _editUploadProgress = 0.0;
  double get editUploadProgress => _editUploadProgress;

  int _editUploadedImagesCount = 0;
  int get editUploadedImagesCount => _editUploadedImagesCount;

  int _editTotalNewImages = 0;
  int get editTotalNewImages => _editTotalNewImages;

  String? _titleError;
  String? get titleError => _titleError;

  String? _descError;
  String? get descError => _descError;

  String? _selectedCategoryId;
  String? get selectedCategoryId => _selectedCategoryId;

  String? _categoryError;
  String? get categoryError => _categoryError;

  List<String> _suggestedAddresses = const [];
  List<String> get suggestedAddresses => _suggestedAddresses;

  bool _isAddressPrefilled = false;
  bool get isAddressPrefilled => _isAddressPrefilled;

  bool _saveAsDefaultAddress = true;
  bool get saveAsDefaultAddress => _saveAsDefaultAddress;

  String? _currentUserId;
  bool _isSettingAddressProgrammatically = false;
  bool _disposed = false;

  CreateReportController({
    ImagePicker? imagePicker,
    ReportUploadMediaFn? uploadMediaFn,
    ReportBackgroundUploadService? uploadService,
    ResidentAddressStorage? addressStorage,
    Future<UserModel?> Function()? getUserFn,
    bool autoLoadLocation = true,
    bool autoLoadAddress = true,
  })  : _imagePicker = imagePicker ?? ImagePicker(),
        _uploadMediaFn = uploadMediaFn,
        _uploadService = uploadService ?? reportBackgroundUploadService,
        _addressStorage = addressStorage ?? residentAddressStorage,
        _getUserFn = getUserFn ?? userStorageService.getUser {
    latController.addListener(_onLatChanged);
    lngController.addListener(_onLngChanged);
    addressController.addListener(_onAddressChanged);
    if (autoLoadLocation) {
      _getCurrentLocation();
    }
    if (autoLoadAddress) {
      unawaited(loadResidentAddress());
    }
  }

  void _onAddressChanged() {
    if (_disposed || _isSettingAddressProgrammatically) return;
    if (_isAddressPrefilled) {
      _isAddressPrefilled = false;
    }
    notifyListeners();
  }

  Future<void> loadResidentAddress() async {
    try {
      final user = await _getUserFn();
      if (_disposed || user == null) return;
      _currentUserId = user.id;

      final suggestions = await _addressStorage.buildSuggestions(
        userId: user.id,
        profileBaseAddress: user.baseAddress,
      );
      final preferred = await _addressStorage.resolvePreferredAddress(
        userId: user.id,
        profileBaseAddress: user.baseAddress,
      );
      if (_disposed) return;

      _suggestedAddresses = suggestions;
      if (!isEditing &&
          addressController.text.trim().isEmpty &&
          preferred != null &&
          preferred.isNotEmpty) {
        _isSettingAddressProgrammatically = true;
        addressController.text = preferred;
        _isSettingAddressProgrammatically = false;
        _isAddressPrefilled = true;
      }
      notifyListeners();
    } catch (_) {
      // Ignore storage errors so report creation stays unblocked.
    }
  }

  void selectSuggestedAddress(String address) {
    _isSettingAddressProgrammatically = true;
    addressController.value = TextEditingValue(
      text: address,
      selection: TextSelection.collapsed(offset: address.length),
    );
    _isSettingAddressProgrammatically = false;
    _isAddressPrefilled = false;
    notifyListeners();
  }

  void clearAddress() {
    _isSettingAddressProgrammatically = true;
    addressController.clear();
    _isSettingAddressProgrammatically = false;
    _isAddressPrefilled = false;
    notifyListeners();
  }

  void setSaveAsDefaultAddress(bool value) {
    if (_saveAsDefaultAddress == value) return;
    _saveAsDefaultAddress = value;
    notifyListeners();
  }

  Future<void> _persistSubmittedAddress(String address) async {
    try {
      final userId = _currentUserId ?? (await _getUserFn())?.id;
      if (userId == null || userId.isEmpty) return;
      await _addressStorage.recordSubmittedAddress(
        userId,
        address,
        saveAsDefault: _saveAsDefaultAddress,
      );
    } catch (_) {
      // Best-effort client-side persistence.
    }
  }

  void initForEdit(ReportDetailModel report) {
    if (_reportToEdit?.id == report.id) return;
    _reportToEdit = report;
    titleController.text = report.title;
    descriptionController.text = report.description;
    _isSettingAddressProgrammatically = true;
    addressController.text = report.address ?? '';
    _isSettingAddressProgrammatically = false;
    _isAddressPrefilled = false;
    locationDescController.text = report.locationDescription ?? '';
    _latitude = report.latitude;
    _longitude = report.longitude;
    latController.text = report.latitude.toString();
    lngController.text = report.longitude.toString();
    _isAnonymous = report.isAnonymous;
    _selectedCategoryId = report.categoryId;
    _categoryError = null;
    _existingImageUrls.clear();
    _existingImageUrls.addAll(report.imageUrls);
    _images.clear();
    notifyListeners();
  }

  void _onLatChanged() {
    final lat = double.tryParse(latController.text);
    if (lat != null && lat != _latitude) {
      _latitude = lat;
      notifyListeners();
    }
  }

  void _onLngChanged() {
    final lng = double.tryParse(lngController.text);
    if (lng != null && lng != _longitude) {
      _longitude = lng;
      notifyListeners();
    }
  }

  void setIsAnonymous(bool value) {
    _isAnonymous = value;
    notifyListeners();
  }

  void setCategoryId(String? categoryId) {
    _selectedCategoryId = categoryId;
    _categoryError = null;
    notifyListeners();
  }

  Future<void> _getCurrentLocation() async {
    // If in edit mode with existing coordinates, do not override
    if (_reportToEdit != null && _latitude != null && _longitude != null) {
      return;
    }

    _isLoadingLocation = true;
    notifyListeners();

    final l10n = lookupAppLocalizations(ui.PlatformDispatcher.instance.locale);

    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        await Geolocator.openLocationSettings();
        throw Exception(l10n.locationServicesDisabled);
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          throw Exception(l10n.locationPermissionsDenied);
        }
      }
      
      if (permission == LocationPermission.deniedForever) {
        throw Exception(l10n.locationPermissionsPermanentlyDenied);
      } 

      Position position = await Geolocator.getCurrentPosition();
      if (_reportToEdit == null) {
        setLocation(position.latitude, position.longitude);
      }
    } catch (e) {
      // Handle location error gracefully
    } finally {
      _isLoadingLocation = false;
      notifyListeners();
    }
  }

  void reloadLocation() {
    _getCurrentLocation();
  }

  void setLocation(double lat, double lng) {
    _latitude = lat;
    _longitude = lng;
    if (latController.text != lat.toString()) latController.text = lat.toString();
    if (lngController.text != lng.toString()) lngController.text = lng.toString();
    notifyListeners();
  }

  Future<void> pickImage(ImageSource source, BuildContext context) async {
    final remaining = maxImages - totalImagesCount;
    if (remaining <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context)!.maxImagesError)),
      );
      return;
    }

    if (source == ImageSource.gallery && remaining >= 2) {
      final pickedFiles = await _imagePicker.pickMultiImage(
        maxWidth: imageMaxDimension,
        maxHeight: imageMaxDimension,
        imageQuality: imageUploadQuality,
        limit: remaining,
      );
      if (pickedFiles.isEmpty) return;

      final selected = pickedFiles.take(remaining).toList();
      final bytesList = await Future.wait(selected.map((f) => f.readAsBytes()));
      _images.addAll(bytesList);
      notifyListeners();
      return;
    }

    final pickedFile = await _imagePicker.pickImage(
      source: source,
      maxWidth: imageMaxDimension,
      maxHeight: imageMaxDimension,
      imageQuality: imageUploadQuality,
    );
    if (pickedFile != null) {
      final bytes = await pickedFile.readAsBytes();
      _images.add(bytes);
      notifyListeners();
    }
  }

  void removeImage(int index) {
    _images.removeAt(index);
    notifyListeners();
  }

  void removeExistingImage(int index) {
    _existingImageUrls.removeAt(index);
    notifyListeners();
  }

  bool validate(BuildContext context, {bool requireCategory = true}) {
    final l10n = AppLocalizations.of(context)!;
    bool isValid = true;
    _titleError = null;
    _descError = null;
    _categoryError = null;

    if (requireCategory &&
        (_selectedCategoryId == null || _selectedCategoryId!.isEmpty)) {
      _categoryError = l10n.reportCategoryRequired;
      isValid = false;
    }

    if (titleController.text.trim().isEmpty) {
      _titleError = l10n.requiredFieldError;
      isValid = false;
    }

    if (descriptionController.text.trim().isEmpty) {
      _descError = l10n.requiredFieldError;
      isValid = false;
    }

    notifyListeners();
    return isValid;
  }

  void submit(
    BuildContext context, {
    Function(ReportModel)? onSuccess,
    bool requireCategory = true,
  }) {
    if (!validate(context, requireCategory: requireCategory)) return;

    final dto = ReportDto(
      title: titleController.text.trim(),
      description: descriptionController.text.trim(),
      imageUrls: [],
      latitude: _latitude ?? 0.0,
      longitude: _longitude ?? 0.0,
      isAnonymous: _isAnonymous,
      address: addressController.text.trim().isEmpty ? null : addressController.text.trim(),
      locationDescription: locationDescController.text.trim().isEmpty ? null : locationDescController.text.trim(),
      categoryId: _selectedCategoryId,
    );

    // Lưu địa chỉ căn hộ vừa nhập (mặc định & gần đây) để tự động điền lần sau (C6)
    if (dto.address != null && dto.address!.isNotEmpty) {
      unawaited(_persistSubmittedAddress(dto.address!));
    }

    // Bắt đầu background upload với bản sao danh sách ảnh (tiến trình hiển thị qua ReportUploadProgressBanner trên Home)
    _uploadService.startUploadAndCreateReport(
      dto,
      List<Uint8List>.from(_images),
      onSuccess: onSuccess,
    );

    // Route về Home ngay lập tức để xem thanh tiến trình trực tiếp
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  Future<bool> submitEdit(
    BuildContext context, {
    Function(ReportDetailModel)? onSuccess,
    bool requireCategory = true,
  }) async {
    if (!validate(context, requireCategory: requireCategory)) return false;
    if (_reportToEdit == null) return false;

    final l10n = AppLocalizations.of(context)!;

    // Business rule: Only pending reports can be edited
    if (_reportToEdit!.status != ReportStatus.pending) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.editReportOnlyPending)),
      );
      return false;
    }

    _isSubmittingEdit = true;
    _editTotalNewImages = _images.length;
    _editUploadedImagesCount = 0;
    _editUploadProgress = _images.isEmpty ? 0.5 : 0.0;
    notifyListeners();

    try {
      // 1. Upload newly picked images concurrently with byte-level progress
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final newUploadedUrls = await uploadImagesConcurrently(
        images: List<Uint8List>.from(_images),
        fileNameBuilder: (i) => 'report_edit_${timestamp}_$i.jpg',
        uploadFn: _uploadMediaFn,
        onProgress: (fraction, completedCount) {
          _editUploadedImagesCount = completedCount;
          _editUploadProgress = (fraction * 0.90).clamp(0.0, 0.90);
          notifyListeners();
        },
      );

      _editUploadProgress = 0.92;
      notifyListeners();

      // 2. Combine existing with new
      final allImages = [..._existingImageUrls, ...newUploadedUrls];

      // 3. Build DTO
      final dto = ReportDto(
        title: titleController.text.trim(),
        description: descriptionController.text.trim(),
        imageUrls: allImages,
        latitude: _latitude ?? 0.0,
        longitude: _longitude ?? 0.0,
        isAnonymous: _isAnonymous,
        address: addressController.text.trim().isEmpty ? null : addressController.text.trim(),
        locationDescription: locationDescController.text.trim().isEmpty ? null : locationDescController.text.trim(),
        categoryId: _selectedCategoryId,
      );

      // 4. Request API
      final response = await reportService.updateReport(_reportToEdit!.id, dto);

      if (response.success && response.data != null) {
        _editUploadProgress = 1.0;
        notifyListeners();
        if (onSuccess != null) {
          onSuccess(response.data!);
        }
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(l10n.updateReportSuccess),
              backgroundColor: Colors.green,
            ),
          );
        }
        return true;
      } else {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(response.message.isNotEmpty ? response.message : l10n.genericError),
              backgroundColor: Colors.red,
            ),
          );
        }
        return false;
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString()),
            backgroundColor: Colors.red,
          ),
        );
      }
      return false;
    } finally {
      _isSubmittingEdit = false;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    titleController.dispose();
    descriptionController.dispose();
    addressController.dispose();
    locationDescController.dispose();
    latController.dispose();
    lngController.dispose();
    super.dispose();
  }
}

final createReportControllerProvider = ChangeNotifierProvider.autoDispose<CreateReportController>((ref) {
  return CreateReportController();
});

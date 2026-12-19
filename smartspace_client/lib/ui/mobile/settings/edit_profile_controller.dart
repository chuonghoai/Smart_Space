import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mobile_shared/core/auth/user_storage_service.dart';
import 'package:mobile_shared/features/auth/services/auth_service.dart';
import 'package:mobile_shared/core/auth/models/user_model.dart';
import 'package:smartspace_client/features/reports/services/resident_address_storage.dart';
import 'package:smartspace_client/l10n/app_localizations.dart';
import 'package:mobile_shared/util/media_upload.dart';

class EditProfileController extends ChangeNotifier {
  final AuthService _authService;
  final MediaUploadUtil _mediaUploadUtil;
  final ResidentAddressStorage _addressStorage;
  final Future<UserModel?> Function() _getUserFn;

  EditProfileController({
    AuthService? service,
    MediaUploadUtil? mediaUpload,
    ResidentAddressStorage? addressStorage,
    Future<UserModel?> Function()? getUserFn,
  })  : _authService = service ?? authService,
        _mediaUploadUtil = mediaUpload ?? mediaUploadUtil,
        _addressStorage = addressStorage ?? residentAddressStorage,
        _getUserFn = getUserFn ?? userStorageService.getUser;

  UserModel? _user;
  UserModel? get user => _user;

  String _defaultApartmentAddress = '';
  String get defaultApartmentAddress => _defaultApartmentAddress;

  bool _isLoading = false;
  bool get isLoading => _isLoading;

  String? _error;
  String? get error => _error;

  // Avatar state — dùng Uint8List bytes để tương thích cả Mobile lẫn Web
  Uint8List? _selectedAvatarBytes;
  Uint8List? get selectedAvatarBytes => _selectedAvatarBytes;

  String? _selectedAvatarName;

  // Gender state
  String? _selectedGender;
  String? get selectedGender => _selectedGender;

  Future<void> loadUser() async {
    _user = await _getUserFn();
    _selectedGender = _user?.gender;
    if (_user != null) {
      _defaultApartmentAddress =
          await _addressStorage.resolvePreferredAddress(
                userId: _user!.id,
                profileBaseAddress: _user!.baseAddress,
              ) ??
              '';
    }
    notifyListeners();
  }

  void setGender(String gender) {
    _selectedGender = gender;
    notifyListeners();
  }

  /// Chọn ảnh từ gallery/camera — đọc bytes thay vì tạo File
  Future<void> selectAvatar(ImageSource source) async {
    try {
      final picker = ImagePicker();
      final pickedFile = await picker.pickImage(source: source);
      if (pickedFile != null) {
        _selectedAvatarBytes = await pickedFile.readAsBytes();
        _selectedAvatarName = pickedFile.name;
        notifyListeners();
      }
    } catch (e) {
      _error = 'Failed to pick image: $e';
      notifyListeners();
    }
  }

  Future<void> saveProfile({
    required BuildContext context,
    required String fullName,
    required String phone,
    String? dateOfBirth,
    String? defaultApartmentAddress,
  }) async {
    final l10n = AppLocalizations.of(context)!;
    if (_isLoading) return;

    if (fullName.trim().isEmpty) {
      _error = l10n.pleaseEnterFullName;
      notifyListeners();
      return;
    }

    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      String? finalAvatarUrl = _user?.avatarUrl;

      if (_selectedAvatarBytes != null) {
        finalAvatarUrl = await _mediaUploadUtil.uploadMedia(
          _selectedAvatarBytes!,
          _selectedAvatarName ?? 'avatar.jpg',
        );
      }

      final response = await _authService.updateProfile(
        fullName.trim(),
        phone.trim(),
        finalAvatarUrl,
        dateOfBirth,
        _selectedGender,
      );

      if (response.success && response.data != null) {
        await userStorageService.saveUser(response.data!);
        if (defaultApartmentAddress != null) {
          await _addressStorage.saveDefaultAddress(
            response.data!.id,
            defaultApartmentAddress,
          );
          _defaultApartmentAddress = defaultApartmentAddress.trim();
        }
        if (context.mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(l10n.profileUpdateSuccess)));
          Navigator.pop(context);
        }
      } else {
        _error = response.message.isNotEmpty
            ? response.message
            : l10n.profileUpdateFailed;
      }
    } catch (e) {
      _error = e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }
}

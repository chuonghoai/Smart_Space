import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:mobile_shared/features/auth/services/auth_service.dart';
import 'package:mobile_shared/mobile_shared.dart';
import 'package:smartspace_staff/features/base_location/services/staff_base_location_service.dart';

class BaseLocationController extends ChangeNotifier {
  final StaffBaseLocationService _service;
  final AuthService _authService;
  final UserStorageService _storage;
  final LocationService _locationService;

  BaseLocationController({
    StaffBaseLocationService? service,
    AuthService? auth,
    UserStorageService? storage,
    LocationService? location,
  }) : _service = service ?? staffBaseLocationService,
       _authService = auth ?? authService,
       _storage = storage ?? userStorageService,
       _locationService = location ?? locationService;

  UserModel? _user;
  UserModel? get user => _user;

  bool _isLoading = false;
  bool get isLoading => _isLoading;

  bool _isSaving = false;
  bool get isSaving => _isSaving;

  bool _isGettingGps = false;
  bool get isGettingGps => _isGettingGps;

  String? _error;
  String? get error => _error;

  Future<UserModel?> loadUser() async {
    _isLoading = true;
    notifyListeners();
    try {
      _user = await _storage.getUser();
      notifyListeners();
      final fresh = await _authService.getMe();
      if (fresh != null) {
        _user = fresh;
      }
      return _user;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<Position?> fetchCurrentGps() async {
    if (_isGettingGps) return null;
    _isGettingGps = true;
    notifyListeners();
    try {
      return await _locationService.getCurrentPosition();
    } finally {
      _isGettingGps = false;
      notifyListeners();
    }
  }

  Future<ApiResponse<UserModel>> saveBaseLocation({
    double? baseLatitude,
    double? baseLongitude,
    String? baseAddress,
    bool clearBaseLocation = false,
  }) async {
    if (_isSaving) {
      return ApiResponse(success: false, message: '');
    }
    _isSaving = true;
    _error = null;
    notifyListeners();

    try {
      final response = await _service.updateBaseLocation(
        baseLatitude: baseLatitude,
        baseLongitude: baseLongitude,
        baseAddress: baseAddress,
        clearBaseLocation: clearBaseLocation,
      );
      if (response.success && response.data != null) {
        _user = response.data;
      } else if (response.message.isNotEmpty) {
        _error = response.message;
      }
      return response;
    } catch (_) {
      return ApiResponse(success: false, message: '');
    } finally {
      _isSaving = false;
      notifyListeners();
    }
  }
}

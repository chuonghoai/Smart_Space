import 'package:mobile_shared/core/constants/use_mock.dart';
import 'package:mobile_shared/mobile_shared.dart';
import 'package:smartspace_staff/features/base_location/repositories/staff_base_location_repo.dart';
import 'package:smartspace_staff/features/base_location/repositories/staff_base_location_repo_api.dart';
import 'package:smartspace_staff/features/base_location/repositories/staff_base_location_repo_mock.dart';

class StaffBaseLocationService {
  final StaffBaseLocationRepo repo;
  final UserStorageService _storage;

  StaffBaseLocationService({
    required this.repo,
    UserStorageService? storage,
  }) : _storage = storage ?? userStorageService;

  Future<ApiResponse<UserModel>> updateBaseLocation({
    double? baseLatitude,
    double? baseLongitude,
    String? baseAddress,
    bool clearBaseLocation = false,
  }) async {
    final response = await repo.updateBaseLocation(
      baseLatitude: baseLatitude,
      baseLongitude: baseLongitude,
      baseAddress: baseAddress,
      clearBaseLocation: clearBaseLocation,
    );
    if (response.success && response.data != null) {
      await _storage.saveUser(response.data!);
    }
    return response;
  }
}

final staffBaseLocationService = StaffBaseLocationService(
  repo: useMock ? StaffBaseLocationRepoMock() : StaffBaseLocationRepoApi(),
);

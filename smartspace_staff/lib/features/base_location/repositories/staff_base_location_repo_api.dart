import 'package:mobile_shared/mobile_shared.dart';
import 'package:smartspace_staff/features/base_location/repositories/staff_base_location_repo.dart';

class StaffBaseLocationRepoApi implements StaffBaseLocationRepo {
  @override
  Future<ApiResponse<UserModel>> updateBaseLocation({
    double? baseLatitude,
    double? baseLongitude,
    String? baseAddress,
    bool clearBaseLocation = false,
  }) {
    return apiClient.put<UserModel>(
      '/staff/base-location',
      data: {
        'baseLatitude': clearBaseLocation ? null : baseLatitude,
        'baseLongitude': clearBaseLocation ? null : baseLongitude,
        'baseAddress': clearBaseLocation ? null : baseAddress,
        'clearBaseLocation': clearBaseLocation,
      },
      decoder: (json) => UserModel.fromJson(json),
    );
  }
}

import 'package:mobile_shared/mobile_shared.dart';
import 'package:smartspace_staff/features/base_location/repositories/staff_base_location_repo.dart';

class StaffBaseLocationRepoMock implements StaffBaseLocationRepo {
  @override
  Future<ApiResponse<UserModel>> updateBaseLocation({
    double? baseLatitude,
    double? baseLongitude,
    String? baseAddress,
    bool clearBaseLocation = false,
  }) async {
    await Future.delayed(const Duration(milliseconds: 250));
    final current = await userStorageService.getUser();
    final updated = UserModel(
      id: current?.id ?? 'staff-mock-1',
      email: current?.email ?? 'staff@smartspace.vn',
      fullname: current?.fullname ?? 'Staff Member',
      avatarUrl: current?.avatarUrl ?? '',
      role: current?.role ?? ERole.staff,
      registrationStatus: current?.registrationStatus,
      phone: current?.phone,
      dateOfBirth: current?.dateOfBirth,
      gender: current?.gender,
      positionName: current?.positionName,
      baseLatitude: clearBaseLocation ? null : baseLatitude,
      baseLongitude: clearBaseLocation ? null : baseLongitude,
      baseAddress: clearBaseLocation ? null : baseAddress,
    );
    return ApiResponse(
      success: true,
      message: 'staff.location.update.success',
      data: updated,
    );
  }
}

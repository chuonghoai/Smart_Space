import 'package:mobile_shared/core/api/api_response.dart';
import 'package:mobile_shared/core/auth/models/user_model.dart';

abstract class StaffBaseLocationRepo {
  Future<ApiResponse<UserModel>> updateBaseLocation({
    double? baseLatitude,
    double? baseLongitude,
    String? baseAddress,
    bool clearBaseLocation = false,
  });
}

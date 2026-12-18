import 'package:mobile_shared/core/auth/app_scope.dart';
import 'package:mobile_shared/core/auth/models/user_model.dart';
import 'package:mobile_shared/core/auth/token_storage.dart';

import '../storage/secured_storage.dart';

const String _baseUserKey = 'user';

class UserStorageService {
  String get _userKey {
    final scope = TokenStorage.scope;
    if (scope == AppScope.unknown) {
      throw Exception('TokenStorage scope not initialized. Call TokenStorage.init() in main.');
    }
    return '${scope.name}.$_baseUserKey';
  }
  Future<void> saveUser(UserModel user) async {
    await securedStorageService.set(_userKey, user);
  }

  Future<UserModel?> getUser() async {
    final data = await securedStorageService.get<Map<String, dynamic>>(
      _userKey,
    );
    if (data == null) return null;
    return UserModel.fromJson(data);
  }

  Future<void> removeUser() async {
    await securedStorageService.remove(_userKey);
  }

  Future<void> clear() async {
    await removeUser();
  }
}

final userStorageService = UserStorageService();

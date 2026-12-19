import 'package:flutter/material.dart';
import 'package:mobile_shared/core/auth/user_storage_service.dart';
import 'package:mobile_shared/features/auth/services/auth_service.dart';
import 'package:mobile_shared/core/auth/models/user_model.dart';
import 'package:smartspace_client/features/app_services/root_scope.dart';
import 'package:smartspace_client/routes/app_router.dart';
import 'package:smartspace_client/routes/router_path.dart';

class SettingsController extends ChangeNotifier {
  UserModel? _user;
  UserModel? get user => _user;

  bool _isLoading = false;
  bool get isLoading => _isLoading;

  String? _error;
  String? get error => _error;

  Future<void> loadUser() async {
    _user = await userStorageService.getUser();
    notifyListeners();
  }

  Future<void> logout() async {
    _isLoading = true;
    notifyListeners();
    try {
      await authService.logout();
      resetRootProviderScope();
      appRouter.go(RouterPath.login);
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }
}

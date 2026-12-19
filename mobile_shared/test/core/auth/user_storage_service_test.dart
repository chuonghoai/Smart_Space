import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_shared/mobile_shared.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  UserModel makeUser(String id, ERole role) => UserModel(
        id: id,
        email: '$id@example.com',
        fullname: 'User $id',
        avatarUrl: '',
        role: role,
      );

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
  });

  group('UserStorageService AppScope isolation', () {
    test('isolates saved user between AppScope.admin and AppScope.client', () async {
      await TokenStorage.init(AppScope.admin);
      await userStorageService.saveUser(makeUser('admin-1', ERole.admin));

      await TokenStorage.init(AppScope.client);
      expect(await userStorageService.getUser(), isNull);

      await userStorageService.saveUser(makeUser('client-1', ERole.client));
      expect((await userStorageService.getUser())?.id, 'client-1');

      await TokenStorage.init(AppScope.admin);
      expect((await userStorageService.getUser())?.id, 'admin-1');
    });

    test('clear() removes only current AppScope user and preserves other scopes', () async {
      await TokenStorage.init(AppScope.admin);
      await TokenStorage.saveAccessToken('admin-token');
      await userStorageService.saveUser(makeUser('admin-1', ERole.admin));

      await TokenStorage.init(AppScope.client);
      await TokenStorage.saveAccessToken('client-token');
      await userStorageService.saveUser(makeUser('client-1', ERole.client));

      await userStorageService.clear();
      expect(await userStorageService.getUser(), isNull);

      await TokenStorage.init(AppScope.admin);
      expect(await TokenStorage.getAccessToken(), 'admin-token');
      expect((await userStorageService.getUser())?.id, 'admin-1');
    });

    test('TokenStorage.init() cleans up legacy unscoped user key', () async {
      FlutterSecureStorage.setMockInitialValues({
        'user': '{"id":"legacy","email":"legacy@example.com","fullname":"Legacy","avatar_url":"","role":"client"}',
      });

      await TokenStorage.init(AppScope.client);
      expect(await securedStorageService.get('user'), isNull);
    });

    test('SecuredStorageService.get() deletes corrupted JSON without clearing other keys', () async {
      FlutterSecureStorage.setMockInitialValues({
        'client.user': '{not-valid-json',
        'admin.access_token': '"admin-token"',
      });

      await TokenStorage.init(AppScope.admin);
      expect(await securedStorageService.get<Map<String, dynamic>>('client.user'), isNull);
      expect(await TokenStorage.getAccessToken(), 'admin-token');
    });
  });
}

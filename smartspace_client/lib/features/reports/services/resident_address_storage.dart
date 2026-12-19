import 'package:shared_preferences/shared_preferences.dart';

/// Client-only local storage for each resident's default and recent apartment
/// addresses used to prefill the Create Report address field (C6).
class ResidentAddressStorage {
  static const int maxRecentAddresses = 3;
  static const String _defaultKeyPrefix = 'resident_default_address_';
  static const String _recentKeyPrefix = 'resident_recent_addresses_';

  String _defaultKey(String userId) => '$_defaultKeyPrefix$userId';
  String _recentKey(String userId) => '$_recentKeyPrefix$userId';

  Future<String?> getDefaultAddress(String userId) async {
    if (userId.trim().isEmpty) return null;
    final prefs = await SharedPreferences.getInstance();
    final value = prefs.getString(_defaultKey(userId))?.trim();
    return (value != null && value.isNotEmpty) ? value : null;
  }

  Future<void> saveDefaultAddress(String userId, String address) async {
    if (userId.trim().isEmpty) return;
    final prefs = await SharedPreferences.getInstance();
    final trimmed = address.trim();
    if (trimmed.isEmpty) {
      await prefs.remove(_defaultKey(userId));
      return;
    }
    await prefs.setString(_defaultKey(userId), trimmed);
    await _prependRecent(prefs, userId, trimmed);
  }

  Future<List<String>> getRecentAddresses(String userId) async {
    if (userId.trim().isEmpty) return const [];
    final prefs = await SharedPreferences.getInstance();
    final stored = prefs.getStringList(_recentKey(userId)) ?? const [];
    return _deduplicate(stored).take(maxRecentAddresses).toList();
  }

  Future<void> recordSubmittedAddress(
    String userId,
    String address, {
    bool saveAsDefault = false,
  }) async {
    if (userId.trim().isEmpty) return;
    final trimmed = address.trim();
    if (trimmed.isEmpty) return;

    final prefs = await SharedPreferences.getInstance();
    await _prependRecent(prefs, userId, trimmed);
    if (saveAsDefault) {
      await prefs.setString(_defaultKey(userId), trimmed);
    }
  }

  /// Resolves the best prefill address for a resident:
  /// 1. Locally saved default apartment address for [userId] (explicit resident override)
  /// 2. [profileBaseAddress] from `UserModel.baseAddress` if non-empty
  /// 3. Most recently submitted apartment address for [userId]
  Future<String?> resolvePreferredAddress({
    required String userId,
    String? profileBaseAddress,
  }) async {
    final savedDefault = await getDefaultAddress(userId);
    if (savedDefault != null) {
      return savedDefault;
    }
    final profile = profileBaseAddress?.trim();
    if (profile != null && profile.isNotEmpty) {
      return profile;
    }
    final recents = await getRecentAddresses(userId);
    return recents.isNotEmpty ? recents.first : null;
  }

  /// Builds up to [maxRecentAddresses] deduplicated quick-select suggestions
  /// combining saved default, profile `baseAddress`, and recent addresses.
  Future<List<String>> buildSuggestions({
    required String userId,
    String? profileBaseAddress,
  }) async {
    final savedDefault = await getDefaultAddress(userId);
    final recents = await getRecentAddresses(userId);
    final candidates = <String>[
      ?savedDefault,
      if (profileBaseAddress != null && profileBaseAddress.trim().isNotEmpty)
        profileBaseAddress.trim(),
      ...recents,
    ];
    return _deduplicate(candidates).take(maxRecentAddresses).toList();
  }

  Future<void> _prependRecent(
    SharedPreferences prefs,
    String userId,
    String address,
  ) async {
    final existing = prefs.getStringList(_recentKey(userId)) ?? const [];
    final updated = _deduplicate([address, ...existing])
        .take(maxRecentAddresses)
        .toList();
    await prefs.setStringList(_recentKey(userId), updated);
  }

  static List<String> _deduplicate(Iterable<String> raw) {
    final seen = <String>{};
    final result = <String>[];
    for (final item in raw) {
      final trimmed = item.trim();
      if (trimmed.isEmpty) continue;
      final normalized = trimmed.toLowerCase();
      if (seen.add(normalized)) {
        result.add(trimmed);
      }
    }
    return result;
  }
}

final residentAddressStorage = ResidentAddressStorage();

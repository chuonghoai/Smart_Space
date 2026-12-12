import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';

enum LocationEnableStatus {
  /// Device location/GPS is enabled (either already on or user accepted the native modal).
  enabled,

  /// User declined Android's native Location Settings Resolution modal.
  denied,

  /// Device location is off and the native resolution modal is unavailable (e.g. non-GMS/iOS/Web).
  unavailable,
}

/// Checks if device location is enabled and, on Android, displays the native
/// Google Play Services Location Settings Resolution dialog directly in-app.
class SosLocationServiceHelper {
  static const MethodChannel _channel = MethodChannel('smartspace_client/location_settings');

  /// Ensures device location service is enabled before starting SOS countdown.
  static Future<LocationEnableStatus> ensureLocationEnabled() async {
    try {
      final isEnabled = await Geolocator.isLocationServiceEnabled();
      if (isEnabled) return LocationEnableStatus.enabled;
    } catch (e) {
      debugPrint('[SOS-Location] isLocationServiceEnabled check failed: $e');
    }

    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      try {
        final result = await _channel.invokeMethod<String>('requestLocationService');
        switch (result) {
          case 'enabled':
            return LocationEnableStatus.enabled;
          case 'denied':
            return LocationEnableStatus.denied;
          default:
            return LocationEnableStatus.unavailable;
        }
      } on PlatformException catch (e) {
        debugPrint('[SOS-Location] Native location dialog failed: $e');
      } on MissingPluginException catch (e) {
        debugPrint('[SOS-Location] Native location channel missing: $e');
      }
    }

    return LocationEnableStatus.unavailable;
  }

  static Future<bool> openLocationSettings() => Geolocator.openLocationSettings();
}

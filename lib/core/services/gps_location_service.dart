import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:get/get.dart';

/// Thin wrapper around Geolocator that exposes observable GPS state.
/// Registered as a permanent singleton in AppBinding.
class GpsLocationService extends GetxService {
  static GpsLocationService get to {
    if (!Get.isRegistered<GpsLocationService>()) {
      Get.put<GpsLocationService>(GpsLocationService(), permanent: true);
    }
    return Get.find<GpsLocationService>();
  }

  // ── observable state ──────────────────────────────────────────────
  final latitude = 0.0.obs;
  final longitude = 0.0.obs;
  final hasLocation = false.obs;
  final isLocationEnabled = false.obs;
  final permissionDenied = false.obs;

  // ── public API ────────────────────────────────────────────────────

  /// Returns `true` when both GPS service is on **and** coordinates are
  /// successfully fetched.
  Future<bool> getCurrentLocation() async {
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      isLocationEnabled.value = serviceEnabled;

      if (!serviceEnabled) {
        hasLocation.value = false;
        return false;
      }

      final permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        final requested = await Geolocator.requestPermission();
        if (requested == LocationPermission.denied ||
            requested == LocationPermission.deniedForever) {
          permissionDenied.value = true;
          hasLocation.value = false;
          return false;
        }
      }

      if (permission == LocationPermission.deniedForever) {
        permissionDenied.value = true;
        hasLocation.value = false;
        return false;
      }

      permissionDenied.value = false;

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 15),
        ),
      );

      latitude.value = position.latitude;
      longitude.value = position.longitude;
      hasLocation.value = true;
      return true;
    } catch (e) {
      debugPrint('⚠️ GpsLocationService: getCurrentLocation error – $e');
      hasLocation.value = false;
      return false;
    }
  }

  /// Records a position fetched elsewhere (e.g. the home location label) so later callers can reuse it.
  void remember(double lat, double lng) {
    if (lat == 0 && lng == 0) return;
    latitude.value = lat;
    longitude.value = lng;
    hasLocation.value = true;
  }

  /// The phone's position if it is already known, without ever showing a permission prompt: the last fetched
  /// position, else the OS's last known fix when permission is already granted. Null when unknown or (0, 0).
  /// Used to geo-target ads.
  Future<({double latitude, double longitude})?> knownPosition() async {
    if (hasLocation.value && !(latitude.value == 0 && longitude.value == 0)) {
      return (latitude: latitude.value, longitude: longitude.value);
    }
    try {
      final permission = await Geolocator.checkPermission();
      if (permission != LocationPermission.always &&
          permission != LocationPermission.whileInUse) {
        return null;
      }
      final pos = await Geolocator.getLastKnownPosition();
      if (pos == null || (pos.latitude == 0 && pos.longitude == 0)) return null;
      remember(pos.latitude, pos.longitude);
      return (latitude: pos.latitude, longitude: pos.longitude);
    } catch (e) {
      debugPrint('GpsLocationService: knownPosition error - $e');
      return null;
    }
  }

  /// Opens the device location settings (to turn GPS on).
  Future<void> openLocationSettings() async {
    await Geolocator.openLocationSettings();
  }

  /// Opens the app-level permission settings.
  Future<void> openAppSettings() async {
    await Geolocator.openAppSettings();
  }

  /// Returns `true` when GPS service is currently enabled.
  Future<bool> checkServiceEnabled() async {
    final enabled = await Geolocator.isLocationServiceEnabled();
    isLocationEnabled.value = enabled;
    return enabled;
  }

  /// Checks whether location permission has been granted.
  Future<LocationPermission> checkPermission() async {
    return Geolocator.checkPermission();
  }

  /// Requests location permission from the user.
  Future<LocationPermission> requestPermission() async {
    return Geolocator.requestPermission();
  }
}
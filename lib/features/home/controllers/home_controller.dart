import 'package:dio/dio.dart';
import 'package:flutter/widgets.dart';
import 'package:geolocator/geolocator.dart';
import 'package:get/get.dart';
import '../../../core/services/deep_link_service.dart';
import '../../../core/services/meta_events_service.dart';
import '../../../core/services/gps_location_service.dart';
import '../../../core/storage/secure_storage_service.dart';
import '../../../core/storage/storage_keys.dart';
import '../../../features/profile/repositories/profile_repository.dart';
import '../data/models/dashboard_model.dart';
import '../data/repositories/dashboard_repository.dart';
import '../../festive/festive_service.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/services/guest_session.dart';

class HomeController extends GetxController {
  final DashboardRepository _repository = DashboardRepository();
  final ProfileRepository _profileRepository = ProfileRepository();

  final isLoading = true.obs;
  final hasError = false.obs;
  final errorMessage = ''.obs;
  final dashboardData = Rxn<DashboardData>();
  final userName = ''.obs;
  final locationLabel = ''.obs;

  @override
  void onReady() {
    super.onReady();
    _loadUserName();
    // ATT waits for the location prompt: iOS drops a second system prompt
    // that is asked for while the first is on screen.
    _loadLocationLabel().whenComplete(
      MetaEventsService.to.requestTrackingAuthorization,
    );
    fetchDashboard();
    // Handle any pending deep link from cold start (e.g. shared vehicle link)
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (Get.isRegistered<DeepLinkService>()) {
        DeepLinkService.to.resumePendingNavigation();
      }
    });
  }

  // ─── Location ────────────────────────────────────────────────

  Future<void> _loadLocationLabel() async {
    try {
      LocationPermission permission = await Geolocator.checkPermission();

      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        locationLabel.value = appL10n.coreSetLocation;
        return;
      }

      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.low,
        ),
      );
      // Shared with ad geo-targeting (home feed, ad taps).
      GpsLocationService.to.remember(pos.latitude, pos.longitude);

      // Pure HTTP reverse geocode — no native dependency
      final dio = Dio();
      final resp = await dio.get<Map<String, dynamic>>(
        'https://nominatim.openstreetmap.org/reverse',
        queryParameters: {
          'lat': pos.latitude,
          'lon': pos.longitude,
          'format': 'json',
          'zoom': 10,
        },
        options: Options(
          headers: {'User-Agent': 'VaahaanApp/1.0'},
          receiveTimeout: const Duration(seconds: 6),
        ),
      );

      final address = resp.data?['address'] as Map<String, dynamic>? ?? {};
      final city =
          (address['city'] ??
                  address['town'] ??
                  address['village'] ??
                  address['county'] ??
                  '')
              as String;
      final state = (address['state'] ?? '') as String;
      locationLabel.value = [city, state].where((s) => s.isNotEmpty).join(', ');
    } catch (_) {
      locationLabel.value = '';
    }
  }

  Future<void> refreshLocation() => _loadLocationLabel();

  // ─── User name ───────────────────────────────────────────────

  Future<void> _loadUserName() async {
    if (GuestSession.isGuest) return;
    try {
      final response = await _profileRepository.fetchProfile();
      if (response.isSuccess && response.data != null) {
        final p = response.data!;
        final fullName = '${p.firstName} ${p.lastName}'.trim();
        userName.value = fullName.isNotEmpty ? fullName : p.username;
      }
    } catch (_) {
      final stored =
          await SecureStorageService.to.read(StorageKeys.userName) ?? '';
      userName.value = stored.trim();
    }
  }

  // ─── Dashboard ───────────────────────────────────────────────

  Future<void> fetchDashboard() async {
    isLoading.value = true;
    hasError.value = false;
    errorMessage.value = '';
    dashboardData.value = null;
    FestiveService.to.load(); // on its own: the dashboard never waits for it
    try {
      final data = await _repository.getDashboardHome();
      if (data != null) {
        dashboardData.value = data;
      } else {
        hasError.value = true;
        errorMessage.value = appL10n.coreFailedToLoadDashboard;
      }
    } catch (e) {
      hasError.value = true;
      errorMessage.value = e.toString();
    } finally {
      isLoading.value = false;
    }
  }
}

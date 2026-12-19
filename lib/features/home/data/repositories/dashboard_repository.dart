import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import '../../../../core/network/network_service.dart';
import '../../../../core/services/gps_location_service.dart';
import '../../../../core/storage/secure_storage_service.dart';
import '../../../../core/storage/storage_keys.dart';
import '../models/dashboard_model.dart';

class DashboardRepository {
  final NetworkService _network = NetworkService.to;

  Future<String?> _getUserId() async {
    try {
      return await SecureStorageService.to.read(StorageKeys.userId);
    } catch (_) {
      return null;
    }
  }

  Future<DashboardData?> getDashboardHome() async {
    final userId = await _getUserId();
    // Lets the backend show ads targeted to a radius around the user (falls back to the profile city).
    final pos = await GpsLocationService.to.knownPosition();
    try {
      final response = await _network.post(
        '/api/v1/dashboard/home',
        data: {
          if (userId != null) 'user_id': userId,
          if (pos != null) 'latitude': pos.latitude,
          if (pos != null) 'longitude': pos.longitude,
        },
      );
      if (response.statusCode == 200) {
        final raw = response.data;
        debugPrint('🏠 Dashboard raw response: $raw');
        if (raw is Map<String, dynamic> &&
            raw['status'] == 'success' &&
            raw['data'] != null) {
          final dataMap = raw['data'] as Map<String, dynamic>;
          debugPrint(
            '🏠 Dashboard feed items: ${(dataMap['feed'] as List?)?.length ?? 0}',
          );
          return DashboardData.fromJson(dataMap);
        }
        debugPrint(
          '🏠 Dashboard: unexpected structure - status=${raw['status']}, hasData=${raw['data'] != null}',
        );
      }
      return null;
    } on DioException catch (e) {
      print('❌ getDashboardHome error: ${e.message}');
      return null;
    }
  }
}

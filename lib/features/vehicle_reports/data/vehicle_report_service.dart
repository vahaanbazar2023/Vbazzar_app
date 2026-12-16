import 'package:dio/dio.dart';

import '../../../core/network/endpoints/api_endpoints.dart';
import '../../../core/network/network_service.dart';
import '../models/vehicle_report_models.dart';

/// Calls /api/v1/vehicle-lookup (user login token required; the path is in
/// NetworkService's secured list).
class VehicleReportService {
  VehicleReportService({NetworkService? network}) : _network = network ?? NetworkService.to;
  final NetworkService _network;

  Future<VehicleReportStatus> status(String vehicleNumber) async {
    final data = await _call(() => _network.get(ApiEndpoints.vehicleLookupStatus(normalizeVehicleNumber(vehicleNumber))));
    return VehicleReportStatus.fromJson(_map(data));
  }

  /// One payment for all [types]. Returns PayU data, or alreadyPurchased.
  Future<VehicleReportCheckout> purchase({
    required String vehicleNumber,
    required List<VehicleReportType> types,
    String? source,
    String? sourceRef,
  }) async {
    final data = await _call(() => _network.post(ApiEndpoints.vehicleLookupPurchase, data: {
          'vehicle_number': normalizeVehicleNumber(vehicleNumber),
          'report_types': [for (final t in types) t.apiKey],
          if (source != null) 'source': source,
          if (sourceRef != null && sourceRef.isNotEmpty) 'source_ref': sourceRef,
        }));
    return VehicleReportCheckout.fromJson(_map(data));
  }

  Future<VehicleReportResult> report(String vehicleNumber, VehicleReportType type) async {
    final data = await _call(
        () => _network.get(ApiEndpoints.vehicleLookupReport(normalizeVehicleNumber(vehicleNumber), type.apiKey)));
    return VehicleReportResult.fromJson(type, _map(data));
  }

  Future<List<VehicleReportPurchase>> myPurchases() async {
    final data = await _call(() => _network.get(ApiEndpoints.vehicleLookupMyPurchases));
    return [
      if (data is List)
        for (final e in data)
          if (e is Map) VehicleReportPurchase.fromJson(Map<String, dynamic>.from(e)),
    ];
  }

  // The backend sends errors in its envelope ({status: error, code, message}), sometimes with HTTP 200.
  Future<dynamic> _call(Future<Response<dynamic>> Function() send) async {
    Response<dynamic> res;
    try {
      res = await send();
    } on DioException catch (e) {
      final body = e.response?.data;
      throw VehicleReportException(
        _message(body) ?? 'Something went wrong. Please try again.',
        code: _code(body) ?? e.response?.statusCode ?? 0,
      );
    }
    final body = res.data;
    if (body is Map && body['status'] == 'success') return body['data'];
    throw VehicleReportException(
      _message(body) ?? 'Something went wrong. Please try again.',
      code: _code(body) ?? res.statusCode ?? 0,
    );
  }

  static Map<String, dynamic> _map(dynamic d) => d is Map ? Map<String, dynamic>.from(d) : <String, dynamic>{};

  static String? _message(dynamic body) {
    if (body is! Map) return null;
    final m = body['message'] ?? body['detail'];
    return m is String && m.isNotEmpty ? m : null;
  }

  static int? _code(dynamic body) => body is Map && body['code'] is num ? (body['code'] as num).toInt() : null;
}

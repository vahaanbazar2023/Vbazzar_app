import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import '../../../core/network/endpoints/api_endpoints.dart';
import '../../../core/storage/secure_storage_service.dart';
import '../../../core/storage/storage_keys.dart';
import '../models/payment_models.dart';
import '../../../core/extensions/context_extensions.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Payment service — handles /payments/initiate & /payments/success|failure
//
// IMPORTANT: All payment API calls use the PRODUCTION base URL
// (https://api.prod.vahaanbazar.in) regardless of the app's default
// NetworkService base URL (which may point to staging).
// ─────────────────────────────────────────────────────────────────────────────

class PaymentService {
  /// Production base URL for all payment API calls.
  static const String _paymentBaseUrl =
      'https://q7imfgydpj.ap-south-1.awsapprunner.com';

  /// Production API key for payment endpoints.
  static const String _paymentApiKey = '7B0F2K4R1MSS3P0D';

  /// Dedicated Dio instance for payment APIs, configured with the production
  /// base URL and production API key.
  late final Dio _paymentDio;

  /// [dio] is for tests only (a fake server); the app always uses the payment server.
  PaymentService({@visibleForTesting Dio? dio}) {
    _paymentDio = dio ?? _createPaymentDio();
  }

  /// Creates a dedicated Dio instance for payment API calls.
  ///
  /// This ensures payment endpoints always hit the production server,
  /// even when the rest of the app is configured for staging.
  Dio _createPaymentDio() {
    final dio = Dio(
      BaseOptions(
        baseUrl: _paymentBaseUrl,
        connectTimeout: const Duration(seconds: 30),
        receiveTimeout: const Duration(seconds: 30),
        sendTimeout: const Duration(seconds: 30),
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
          'X-API-Key': _paymentApiKey,
        },
      ),
    );

    // Add auth token interceptor
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          try {
            final token = await SecureStorageService.to.read(
              StorageKeys.authToken,
            );
            if (token != null && token.isNotEmpty) {
              options.headers['Authorization'] = 'Bearer $token';
              debugPrint('💳 Payment API: Token added to Authorization header');
            } else {
              debugPrint('⚠️ Payment API: No auth token found');
            }
          } catch (e) {
            debugPrint('⚠️ Payment API: Could not get auth token: $e');
          }
          handler.next(options);
        },
        onResponse: (response, handler) {
          debugPrint(
            '✅ Payment API Response ${response.statusCode}: ${response.requestOptions.uri}',
          );
          handler.next(response);
        },
        onError: (error, handler) {
          debugPrint(
            '❌ Payment API Error ${error.response?.statusCode}: ${error.requestOptions.uri}',
          );
          handler.next(error);
        },
      ),
    );

    debugPrint('💳 PaymentService initialized with baseUrl: $_paymentBaseUrl');
    return dio;
  }

  /// Safely converts any dynamic response to Map<String, dynamic>.
  /// Dio may return Map<dynamic, dynamic> depending on content-type.
  Map<String, dynamic> _safeMap(dynamic data) {
    if (data is Map<String, dynamic>) return data;
    if (data is Map) {
      return data.map((k, v) => MapEntry(k.toString(), v));
    }
    if (data is String) {
      try {
        final decoded = jsonDecode(data);
        if (decoded is Map) {
          return decoded.map((k, v) => MapEntry(k.toString(), v));
        }
      } catch (_) {}
    }
    return {};
  }

  // ── Initiate payment ──────────────────────────────────────────────────────
  Future<InitiatePaymentRes> initiatePayment(InitiatePaymentReq req) async {
    try {
      debugPrint(
        '💳 Payment API: Initiating payment with request: ${req.toJson()}',
      );
      debugPrint(
        '💳 Payment API: Full URL: $_paymentBaseUrl${ApiEndpoints.paymentInitiate}',
      );

      final response = await _paymentDio.post(
        ApiEndpoints.paymentInitiate,
        data: req.toJson(),
      );

      debugPrint('📦 response.data type: ${response.data.runtimeType}');
      return InitiatePaymentRes.fromJson(_safeMap(response.data));
    } on DioException catch (e) {
      debugPrint('❌ /payments/initiate DioException: ${e.message}');
      debugPrint('❌ Response data: ${e.response?.data}');
      final msg = e.response?.data is Map
          ? (e.response?.data['message'] as String? ??
                appL10n.corePaymentInitiationFailed)
          : appL10n.corePaymentInitiationFailed;
      return InitiatePaymentRes(
        status: 'error',
        code: e.response?.statusCode ?? 500,
        message: msg,
      );
    } catch (e) {
      debugPrint('❌ initiatePayment unexpected error: $e');
      return InitiatePaymentRes(
        status: 'error',
        code: 500,
        message: appL10n.coreUnexpectedError(e.toString()),
      );
    }
  }

  // ── Buy add-ons on a running auction access plan ─────────────────────────
  /// POST /api/v1/plan-addons/buy: starts a PayU payment for [addons] on the running plan [userSubCode], at their
  /// full price; on success they run until the plan ends. Same response shape as /payments/initiate.
  Future<InitiatePaymentRes> buyPlanAddons({
    required String userSubCode,
    required List<String> addons,
  }) async {
    try {
      final response = await _paymentDio.post(
        ApiEndpoints.planAddonsBuy,
        data: {'user_sub_code': userSubCode, 'addons': addons},
      );
      return InitiatePaymentRes.fromJson(_safeMap(response.data));
    } on DioException catch (e) {
      debugPrint('❌ /plan-addons/buy DioException: ${e.message}');
      final msg = e.response?.data is Map
          ? (e.response?.data['message'] as String? ??
                appL10n.corePaymentInitiationFailed)
          : appL10n.corePaymentInitiationFailed;
      return InitiatePaymentRes(
        status: 'error',
        code: e.response?.statusCode ?? 500,
        message: msg,
      );
    } catch (e) {
      return InitiatePaymentRes(
        status: 'error',
        code: 500,
        message: appL10n.coreUnexpectedError(e.toString()),
      );
    }
  }

  // ── Sign a PayU SDK hash on the backend ───────────────────────────────────
  /// Forwards PayU Checkout Pro's `generateHash` request to the backend and
  /// returns the signed hash, or null when the backend refuses or is unreachable.
  Future<String?> signPayuHash({
    required String hashName,
    required String hashString,
    String? hashType,
    String? postSalt,
  }) async {
    try {
      final response = await _paymentDio.post(
        ApiEndpoints.paymentPayuHash,
        data: {
          'hashName': hashName,
          'hashString': hashString,
          if (hashType != null) 'hashType': hashType,
          if (postSalt != null) 'postSalt': postSalt,
        },
      );
      final body = _safeMap(response.data);
      final data = body['data'];
      if (data is Map &&
          data['hash'] is String &&
          (data['hash'] as String).isNotEmpty) {
        return data['hash'] as String;
      }
      debugPrint('❌ /payments/payu-hash refused $hashName: ${body['message']}');
    } catch (e) {
      debugPrint('❌ /payments/payu-hash failed for $hashName: $e');
    }
    return null;
  }

  // ── Report payment success to backend ─────────────────────────────────────
  Future<InitiatePaymentRes> reportPaymentSuccess(
    PaymentStatusCallback callback,
  ) async {
    try {
      debugPrint(
        '💳 Payment API: Reporting success for txnId: ${callback.txnId}',
      );
      debugPrint(
        '💳 Payment API: Full URL: $_paymentBaseUrl${ApiEndpoints.paymentSuccess}',
      );

      final response = await _paymentDio.post(
        ApiEndpoints.paymentSuccess,
        data: callback.toJson(),
      );
      return InitiatePaymentRes.fromJson(_safeMap(response.data));
    } on DioException catch (e) {
      debugPrint('❌ /payments/success DioException: ${e.message}');
      final msg = e.response?.data is Map
          ? (e.response?.data['message'] as String? ??
                appL10n.corePaymentSuccessReportFailed)
          : appL10n.corePaymentSuccessReportFailed;
      return InitiatePaymentRes(
        status: 'error',
        code: e.response?.statusCode ?? 500,
        message: msg,
      );
    } catch (e) {
      return InitiatePaymentRes(
        status: 'error',
        code: 500,
        message: appL10n.coreUnexpectedError(e.toString()),
      );
    }
  }

  // ── Report payment failure to backend ─────────────────────────────────────
  Future<InitiatePaymentRes> reportPaymentFailure(
    PaymentStatusCallback callback,
  ) async {
    try {
      debugPrint(
        '💳 Payment API: Reporting failure for txnId: ${callback.txnId}',
      );
      debugPrint(
        '💳 Payment API: Full URL: $_paymentBaseUrl${ApiEndpoints.paymentFailure}',
      );

      final response = await _paymentDio.post(
        ApiEndpoints.paymentFailure,
        data: callback.toJson(),
      );
      return InitiatePaymentRes.fromJson(_safeMap(response.data));
    } on DioException catch (e) {
      debugPrint('❌ /payments/failure DioException: ${e.message}');
      final msg = e.response?.data is Map
          ? (e.response?.data['message'] as String? ??
                appL10n.corePaymentFailureReportFailed)
          : appL10n.corePaymentFailureReportFailed;
      return InitiatePaymentRes(
        status: 'error',
        code: e.response?.statusCode ?? 500,
        message: msg,
      );
    } catch (e) {
      return InitiatePaymentRes(
        status: 'error',
        code: 500,
        message: appL10n.coreUnexpectedError(e.toString()),
      );
    }
  }
}

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter/material.dart' show AlertDialog, Text, TextButton;
import 'package:dio/dio.dart' hide Response, FormData;
import 'package:dio/dio.dart' as dio show Response, FormData;
import 'package:get/get.dart';
import '../storage/secure_storage_service.dart';
import '../storage/local_storage_service.dart';
import '../storage/storage_keys.dart';
import 'api_constants.dart';
import '../extensions/context_extensions.dart';
import '../services/guest_session.dart';

class NetworkService extends GetxService {
  static NetworkService get to {
    try {
      return Get.find<NetworkService>();
    } catch (e) {
      // If not found, register it now and return
      print('⚠️ NetworkService not found - registering now as fallback');
      final service = NetworkService();
      Get.put<NetworkService>(service, permanent: true);
      print('✅ NetworkService registered via fallback');
      return service;
    }
  }

  late final Dio _dio;

  String get baseUrl => ApiConstants.baseUrl;

  NetworkService() {
    _initializeDio();
  }

  @override
  void onInit() {
    super.onInit();
  }

  void _initializeDio() {
    _dio = Dio(
      BaseOptions(
        baseUrl: baseUrl,
        connectTimeout: ApiConstants.connectTimeout,
        receiveTimeout: ApiConstants.receiveTimeout,
        sendTimeout: ApiConstants.sendTimeout,
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
          'X-API-Key': ApiConstants.apiKey,
        },
      ),
    );
    _setupInterceptors();
    print('🌐 NetworkService initialized with baseUrl: $baseUrl');
  }

  /// Get all secured API paths that require authentication
  List<String> get _securedPaths => [
    // Dashboard endpoints
    '/api/v1/dashboard/profile',
    '/api/v1/dashboard/profile-update',
    '/api/v1/dashboard/change-password',
    '/api/v1/dashboard/categories-home',
    '/api/v1/dashboard/auction-refund-initiate',
    '/api/v1/dashboard/categories-home',
    '/api/v2/dashboard/home',
    '/api/v1/dashboard/global-search',
    '/api/v1/push-notifications/history/search',
    '/api/v1/push-notifications/history/read-status/by-user',
    '/api/v1/push-notifications/history',
    '/api/v1/auth/refresh-token',
    '/api/v1/auth/verify-otp',
    '/api/v1/auth/logout',
    '/api/v2/auth/delete-account',

    // Auction endpoints
    '/api/v1/auctions/auction-listings-pagination',
    '/api/v1/auctions/auction-listings',
    '/api/v1/auctions/vehicle-listings',
    '/api/v1/auctions/vehicle-listings-pagination',
    '/api/v1/auctions/auction-vehicle-bid',
    '/api/v1/auctions/auction-my-bids',
    '/api/v1/auctions/auction-my-wins',
    '/api/v1/auctions/winning-letter',
    '/api/v1/auctions/update-insurance-interest',
    '/api/v1/auctions/vehicle-search',
    '/api/v1/auctions/vehicle-excel-download',
    '/api/v1/approved-veh/appr-veh-categories',
    '/api/v1/approved-veh/appr-veh-listings',
    '/api/v1/approved-veh/appr-veh-submit',
    '/api/v1/approved-veh/appr-veh-user-interest',
    '/api/v1/approved-veh/appr-veh-user-booked',
    '/api/v1/approved-veh/appr-veh-auction-lookup',
    '/api/v1/auctions/live-auction-category-counts',
    '/api/v1/auctions/wishlist/toggle',
    '/api/v1/auctions/watchlist/toggle',
    '/api/v1/auctions/auto-bid/toggle',
    // Bank list for the auction "Client Name" filter. Without the token the
    // 401 is treated as an expired session and logs the user out.
    '/api/v1/auctions/auction-banks',

    // Subscription endpoints
    '/api/v1/subscription/subscription-listing',
    '/api/v1/subscription/my-subscriptions',
    '/api/v1/subscription/profile-subscription-categories',
    '/api/v1/subscription/combo-listing',

    // Salvage auctions and auction plan add-ons: every endpoint needs the user's token. Without it the 401
    // is treated as an expired session and logs the user out.
    '/api/v1/salvage-auctions/',
    '/api/v1/plan-addons/',

    // Location endpoints that require authentication
    '/api/v1/locations/regions',

    // Payment endpoints
    '/api/v1/payments/initiate',
    '/api/v1/payments/status',
    '/api/v1/payments/',
    '/api/v1/payments/success',
    '/api/v1/payments/failure',

    // Legacy paths for backward compatibility
    '/profile',
    '/api/v1/dashboard/',

    // Buy and Sell
    '/api/v1/sell-buy/vehicle-categories',
    '/api/v1/sell-buy/vehicle-brands',
    '/api/v1/sell-buy/vehicle-listings',
    '/api/v1/sell-buy/tyres',
    '/api/v1/sell-buy/sell-vehicle',
    '/api/v1/sell-buy/list-sell-vehicles',
    '/api/v1/sell-buy/update-sell-vehicles',
    '/api/v1/sell-buy/list-buy-vehicles',
    '/api/v1/sell-buy/list-buy-subscribed-vehicles',
    '/api/v1/sell-buy/vehical-category-form-fields',
    '/api/v1/sell-buy/vehical-category-filters',
    '/api/v1/sell-buy/vehical-category-list-by-filters',
    '/api/v1/sell-buy/vehicle-category-form-fields',
    '/api/v1/sell-buy/vehicle-category-filters',
    '/api/v1/sell-buy/vehicle-category-list-by-filters',
    '/api/v1/sell-buy/sb-vehicle-sold',
    '/api/v1/sell-buy/user-interest',
    '/api/v1/sell-buy/vehicle-access-status',
    '/api/v1/sell-buy/vehicle/',
    '/api/v1/sell-buy/sell-lead',

    // Payment v2
    '/api/v2/payments/initiate',
    '/api/v2/payments/',
    '/api/v2/payments/success',
    '/api/v2/payments/failure',
    '/api/v2/payments/get-checkout-details',

    // Auth v2
    '/api/v2/auth/complete-profile',
    '/api/v2/auth/language',

    // Insurance and Finance
    '/api/v1/insurance-finance/insurance-request',
    '/api/v1/insurance-finance/finance-request',
    '/api/v1/insurance-finance/vehicle-listings-quotes',

    // Inspection and valuation
    '/api/v1/inspection-valuation/my-inspections',
    '/api/v1/inspection-valuation/agent-valuation-form',
    '/api/v1/inspection-valuation/customer-inspection-form',
    '/api/v1/inspection-valuation/valuation-dropdown-options',
    '/api/v1/service-support/list-mechanics',
    '/api/v1/service-support/user-mechanic-subscription',

    // Spare parts
    '/api/v1/spares-fms/list-spares',
    '/api/v1/spares-fms/user-spare-interest',
    '/api/v1/spares-fms/list-shops',
    '/api/v1/spares-fms/user-shop-subscription',
    '/api/v1/spares-fms/user-spares-orders-listing',

    // Vendor self-service (shop enrol, spare listing, my listings)
    '/api/v1/spares-fms-vendor/',

    // wallet
    '/api/v1/wallet/eligibility',
    '/api/v1/wallet/dashboard',
    '/api/v1/wallet/cash-out',
    '/api/v1/wallet/cash-out/eligibility',
    '/api/v1/wallet/cash-out/history',

    // Share & Refer
    // NOTE: '/api/v1/share/validate-referral-code' is intentionally NOT listed —
    // it is API-key only so it can be called on the signup screen, before login.
    '/api/v1/share/generate-link',
    '/api/v1/share/referral-link',

    // Partner with us (Vendor / Mechanic / Spare Part Shop)
    '/api/v1/partner/request',
    '/api/v1/partner/my-request',
    '/api/v1/vehicle-lookup/',

    // Vendor portal (approved vendors: summary, inventory, orders)
    '/api/v1/vendor-portal/',

    // Reward Coins
    '/api/v1/reward-coins/balance',
    '/api/v1/reward-coins/transactions',
    '/api/v1/reward-coins/conversion-eligibility',
    '/api/v1/reward-coins/convert-to-wallet',

    // Leads
    '/api/v1/leads',
    '/api/v1/leads/my-list',
    '/api/v1/leads/admin',
    '/api/v1/leads/admin/list',

    // Revvot
    '/api/v1/revvot/sessions',

    // Approved vehicles (additional)
    '/api/v1/approved-veh',

    // Auction (additional)
    '/api/v1/auctions/auction-my-bids-pagination',
    '/api/v1/auctions/auction-my-wins-pagination',
    '/api/v1/auctions/my-bids',
    '/api/v1/auctions/my-wins',
    '/api/v1/auction-inspection',


    '/api/v1/partner/my-request',
  ];

  /// Exposes the allow-list check to tests.
  @visibleForTesting
  bool requiresAuthenticationForTest(String path) =>
      _requiresAuthentication(path);

  /// Check if a path requires authentication
  bool _requiresAuthentication(String path) {
    for (int i = 0; i < _securedPaths.length; i++) {
      final securedPath = _securedPaths[i];
      final containsMatch = path.contains(securedPath);
      final startsWithMatch = path.startsWith(securedPath);
      final matches = containsMatch || startsWithMatch;

      if (matches) {
        return true;
      }
    }
    return false;
  }

  void _setupInterceptors() {
    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          // Check if this is a secured path
          bool isSecuredPath = _requiresAuthentication(options.path);

          if (isSecuredPath) {
            try {
              String? token = await SecureStorageService.to.read(
                StorageKeys.authToken,
              );

              print('🔑 Secured path: ${options.path}');
              print(
                '🔑 Token: ${token != null ? '${token.substring(0, 20)}...' : 'null'}',
              );

              if (token != null && token.isNotEmpty) {
                options.headers['Authorization'] = 'Bearer $token';
                print('✅ Authorization header added');
              } else {
                print('⚠️ No token found for secured path');
              }
            } catch (e) {
              print('❌ Error getting token: $e');
            }
          }

          handler.next(options);
        },
        onResponse: (response, handler) {
          print(
            '✅ Response ${response.statusCode}: ${response.requestOptions.path}',
          );
          handler.next(response);
        },
        onError: (error, handler) async {
          print(
            '❌ Error ${error.response?.statusCode}: ${error.requestOptions.path}',
          );

          if (error.response?.statusCode == 401) {
            // Check if this is a logout API call - don't handle 401 for logout
            final requestPath = error.requestOptions.path;
            if (!requestPath.contains('/api/v1/auth/logout')) {
              await _handleUnauthorized();
            }
          }
          if (error.response?.statusCode == 403) {
            _maybeAskGuestToSignIn(error.requestOptions.path, error.response?.data);
            _maybeShowIncompleteProfileWarning(error.response?.data);
          }
          handler.next(error);
        },
      ),
    );
  }

  /// Reads screens make on their own (profile, wallet, notifications ...). A guest gets 403 on these too,
  /// but that must not pop up a sign-in prompt while they are just browsing.
  static const _guestBackgroundPaths = [
    '/api/v1/dashboard/profile',
    '/api/v1/dashboard/activity-summary',
    '/api/v1/wallet/',
    '/api/v1/reward-coins/',
    '/api/v1/push-notifications/',
    '/api/v1/subscription/',
    '/api/v2/auth/language',
  ];

  /// The server answers the browse-only guest with 403 "Please sign in to continue" on account actions
  /// that the app did not gate itself: ask them to sign in.
  void _maybeAskGuestToSignIn(String path, dynamic body) {
    if (!GuestSession.isGuest) return;
    final message = body is Map ? '${body['message'] ?? body['detail'] ?? ''}' : '$body';
    if (!message.toLowerCase().contains('sign in')) return;
    if (_guestBackgroundPaths.any(path.contains)) return;
    GuestSession.promptSignIn();
  }

  bool _incompleteProfileWarningShown = false;

  /// Backend answers 403 "Registration is incomplete" for users who haven't
  /// filled their profile. Show a dismissible, non-blocking reminder once.
  void _maybeShowIncompleteProfileWarning(dynamic body) {
    if (_incompleteProfileWarningShown) return;
    final message = body is Map ? '${body['message'] ?? body['detail'] ?? ''}' : '';
    if (!message.toLowerCase().contains('incomplete')) return;
    if (Get.currentRoute == '/complete-profile' || Get.isDialogOpen == true) {
      return;
    }
    _incompleteProfileWarningShown = true;
    Get.dialog(
      AlertDialog(
        title: const Text('Complete your profile'),
        content: const Text(
          'Your profile is incomplete. Some features may be limited until you complete it.',
        ),
        actions: [
          TextButton(onPressed: () => Get.back(), child: const Text('Later')),
          TextButton(
            onPressed: () {
              Get.back();
              Get.toNamed('/complete-profile');
            },
            child: const Text('Complete now'),
          ),
        ],
      ),
    );
  }

  Future<void> _handleUnauthorized() async {
    final currentRoute = Get.currentRoute;
    const authRoutes = [
      '/login',
      '/login-with-otp',
      '/login-username',
      '/register',
      '/verify-otp',
      '/ForgotPasswordScreen', // opened with Get.to from the login screen
      '/splash',
    ];

    if (authRoutes.contains(currentRoute)) {
      return;
    }

    print('🔒 401 Unauthorized detected - handling session expired');

    // Try to get AuthController and handle session expired
    try {
      if (Get.isRegistered<dynamic>(tag: 'AuthController')) {
        // AuthController exists, perform fallback
        await _handleSessionExpiredFallback();
      } else {
        await _handleSessionExpiredFallback();
      }
    } catch (e) {
      print(
        '🔒 AuthController not found, performing fallback session expired handling',
      );
      await _handleSessionExpiredFallback();
    }
  }

  Future<void> _handleSessionExpiredFallback() async {
    await SecureStorageService.to.delete(StorageKeys.authToken);
    await SecureStorageService.to.delete(StorageKeys.refreshToken);
    LocalStorageService.to.setBool(StorageKeys.isGuest, false);
    LocalStorageService.to.setBool('is_logged_in', false);

    Get.snackbar(
      appL10n.coreSessionExpiredTitle,
      appL10n.coreSessionExpiredMessage,
      snackPosition: SnackPosition.TOP,
      backgroundColor: Get.theme.colorScheme.errorContainer,
      colorText: Get.theme.colorScheme.onErrorContainer,
      duration: const Duration(seconds: 3),
    );

    Get.offAllNamed('/login-with-otp');
  }

  // ═══════════════════════════════════════════════════════════════
  // HTTP Methods
  // ═══════════════════════════════════════════════════════════════

  Future<dio.Response<T>> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
    Options? options,
    CancelToken? cancelToken,
  }) async {
    return await _dio.get<T>(
      path,
      queryParameters: queryParameters,
      options: options,
      cancelToken: cancelToken,
    );
  }

  Future<dio.Response<T>> post<T>(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
    CancelToken? cancelToken,
  }) async {
    return await _dio.post<T>(
      path,
      data: data,
      queryParameters: queryParameters,
      options: options,
      cancelToken: cancelToken,
    );
  }

  Future<dio.Response<T>> put<T>(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
    CancelToken? cancelToken,
  }) async {
    return await _dio.put<T>(
      path,
      data: data,
      queryParameters: queryParameters,
      options: options,
      cancelToken: cancelToken,
    );
  }

  Future<dio.Response<T>> patch<T>(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
    CancelToken? cancelToken,
  }) async {
    return await _dio.patch<T>(
      path,
      data: data,
      queryParameters: queryParameters,
      options: options,
      cancelToken: cancelToken,
    );
  }

  Future<dio.Response<T>> delete<T>(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
    CancelToken? cancelToken,
  }) async {
    return await _dio.delete<T>(
      path,
      data: data,
      queryParameters: queryParameters,
      options: options,
      cancelToken: cancelToken,
    );
  }

  Future<dio.Response> download(
    String urlPath,
    String savePath, {
    ProgressCallback? onReceiveProgress,
    CancelToken? cancelToken,
    bool deleteOnError = true,
    String lengthHeader = Headers.contentLengthHeader,
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    return await _dio.download(
      urlPath,
      savePath,
      onReceiveProgress: onReceiveProgress,
      cancelToken: cancelToken,
      deleteOnError: deleteOnError,
      lengthHeader: lengthHeader,
      queryParameters: queryParameters,
      options: options,
    );
  }

  Future<dio.Response<T>> upload<T>(
    String path,
    dio.FormData formData, {
    ProgressCallback? onSendProgress,
    CancelToken? cancelToken,
    Options? options,
  }) async {
    return await _dio.post<T>(
      path,
      data: formData,
      onSendProgress: onSendProgress,
      cancelToken: cancelToken,
      options: options,
    );
  }

  // ═══════════════════════════════════════════════════════════════
  // Utility Methods
  // ═══════════════════════════════════════════════════════════════

  void updateBaseUrl(String newBaseUrl) {
    _dio.options.baseUrl = newBaseUrl;
    print('🌐 Base URL updated to: $newBaseUrl');
  }

  void clearCache() {
    _dio.interceptors.clear();
    _setupInterceptors();
    print('🗑️ Interceptors cleared and reset');
  }

  Dio get dioInstance => _dio;
}

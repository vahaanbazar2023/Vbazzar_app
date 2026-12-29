import 'dart:async';
import 'dart:io' show Platform;

import 'package:app_links/app_links.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:get/get.dart';
import 'package:play_install_referrer/play_install_referrer.dart';

import '../design_system/molecules/custom_snackbar.dart';
import '../services/logger_service.dart';
import '../storage/local_storage_service.dart';
import '../storage/secure_storage_service.dart';
import '../storage/storage_keys.dart';
import '../../routes/app_routes.dart';
import '../../features/approved_vehicles/services/approved_access_gate.dart';
import '../../features/approved_vehicles/data/repositories/approved_vehicle_repository_impl.dart';
import '../../features/auth/controllers/auth_controller.dart';
import '../../features/subscription/models/plan_addon.dart';
import '../../features/subscription/services/plan_addon_gate.dart';

/// DeepLinkService handles inbound universal links and App Links.
///
/// URL format:
///   https://www.vahaanbazar.com/vehicle/{sb_vehicle_id}?ref={user_id}
///   https://www.vahaanbazar.com/approved-vehicle/{approved_vehicle_id}?ref=...
///   https://www.vahaanbazar.com/auction/{auction_id}?ref=...
///   https://www.vahaanbazar.com/auction-vehicle/{vehicle_id}?ref=...
///   https://www.vahaanbazar.com/referral?ref={user_id}
/// (the old https://vahaanbazar.in links keep working)
///
/// The service:
///   1. On cold start: reads the initial link (if any) and stores
///      referral_code + content info in local storage for OTP verify.
///   1b. First launch after an Android install from a shared link: the website's
///      /open page sent the user to the Play Store with the shared content in the
///      install referrer; it is read once and handled like the link itself.
///   2. On warm resume: navigates immediately to the vehicle detail.
///
/// Register in AppBinding / AppLifecycle and call initialize() once.
class DeepLinkService extends GetxService {
  static DeepLinkService get to => Get.find();

  late final AppLinks _appLinks;
  StreamSubscription<Uri>? _sub;

  // Keys used to persist the pending deep-link across sessions
  static const _kPendingRef = 'pending_referral_code';
  static const _kPendingContentType = 'pending_content_type';
  static const _kPendingContentId = 'pending_content_id';
  // Set once the Play install referrer has been read (it is the same on every launch of this install).
  static const _kInstallReferrerChecked = 'install_referrer_checked';

  /// Content type for "the Approved Vehicles section" (a push about several
  /// newly approved vehicles), opened behind the plan check.
  static const approvedVehiclesSection = 'approved_vehicles';

  /// Set once home has loaded (resumePendingNavigation ran): from then on a
  /// push tap can navigate straight away.
  bool _homeReady = false;

  @override
  void onInit() {
    super.onInit();
    _appLinks = AppLinks();
  }

  @override
  void onClose() {
    _sub?.cancel();
    super.onClose();
  }

  bool _coldStartHandled = false;

  // ── Public API ─────────────────────────────────────────────────

  /// Call once after the app has finished bootstrapping.
  Future<void> initialize() async {
    // 1. Handle cold-start link (app was opened via link while not running)
    try {
      final initial = await _appLinks.getInitialLink();
      if (initial != null) {
        LoggerService.to.info('[DeepLink] Cold-start URI: $initial');
        _coldStartHandled = true;
        _handleUri(initial, isColdStart: true);
      }
    } catch (e) {
      LoggerService.to.error('[DeepLink] getInitialLink error: $e');
    }

    // 1b. Deferred deep link: installed from a shared link, now opened for the first time.
    if (!_coldStartHandled) unawaited(_checkInstallReferrer());

    // 2. Listen for warm-start links (app already running)
    _sub = _appLinks.uriLinkStream.listen((uri) {
      // Skip the warm-start event that fires simultaneously with cold-start
      if (_coldStartHandled) {
        _coldStartHandled = false;
        LoggerService.to.info(
          '[DeepLink] Skipping duplicate warm-start after cold-start',
        );
        return;
      }
      LoggerService.to.info('[DeepLink] Warm-start URI: $uri');
      _handleUri(uri, isColdStart: false);
    }, onError: (e) => LoggerService.to.error('[DeepLink] stream error: $e'));
  }

  /// Returns a pending referral code saved during cold start (used in
  /// OTP verify so it can be sent to the backend).
  String? consumePendingReferralCode() {
    final code = LocalStorageService.to.read<String>(_kPendingRef);
    if (code != null && code.isNotEmpty) {
      LocalStorageService.to.remove(_kPendingRef);
      LocalStorageService.to.remove(_kPendingContentType);
      LocalStorageService.to.remove(_kPendingContentId);
    }
    return code;
  }

  /// Reads the pending referral code without clearing it (used to prefill
  /// the referral input on the verify-OTP screen).
  String? peekPendingReferralCode() =>
      LocalStorageService.to.read<String>(_kPendingRef);

  /// Clears only the stored referral code once it has been used.
  void clearPendingReferralCode() =>
      LocalStorageService.to.remove(_kPendingRef);

  String? consumePendingContentType() =>
      LocalStorageService.to.read<String>(_kPendingContentType);

  String? consumePendingContentId() =>
      LocalStorageService.to.read<String>(_kPendingContentId);

  // ── URI parsing & routing ──────────────────────────────────────

  /// path prefix -> content_type understood by POST /api/v2/auth/verify-otp
  static const _pathTypes = <String, String>{
    'vehicle': 'buy_vehicle',
    'v': 'buy_vehicle',
    'approved-vehicle': 'approved_vehicle',
    'auction': 'live_auction',
    'auction-vehicle': 'auction_vehicle',
  };

  void _handleUri(Uri uri, {required bool isColdStart}) {
    final segments = uri.pathSegments.where((s) => s.isNotEmpty).toList();
    // App shares are https://www.vahaanbazar.com/open/<type>/<id>?ref=… — drop the
    // "open" prefix; the rest is the same as the older un-prefixed links.
    if (segments.isNotEmpty && segments.first == 'open') segments.removeAt(0);
    final ref = uri.queryParameters['ref']; // referral code

    LoggerService.to.info(
      '[DeepLink] path=${uri.path} ref=$ref coldStart=$isColdStart',
    );
    if (segments.isEmpty) return;

    final head = segments.first;
    if (head == 'referral') {
      _persistPending(ref: ref, contentType: 'referral_dashboard');
      return;
    }

    final contentType = _pathTypes[head];
    final contentId = segments.length > 1 ? segments[1].trim() : '';
    if (contentType == null || contentId.isEmpty) return;

    // Always persist referral code + content (needed if the user must sign up
    // or log in before the screen can open).
    _persistPending(ref: ref, contentType: contentType, contentId: contentId);

    // Warm start: open immediately. Cold start: resumePendingNavigation()
    // runs once home is loaded (and the user is logged in).
    if (!isColdStart) _openContent(contentType, contentId);
  }

  /// Reads the Play install referrer once per install (Android only). An install that came from a link shared in
  /// the app carries the shared content and the sharer's referral code; it is handled like a cold-start link:
  /// the code is kept for sign-up and the content opens once the user is in.
  Future<void> _checkInstallReferrer() async {
    if (!Platform.isAndroid) return;
    if (LocalStorageService.to.read<bool>(_kInstallReferrerChecked) == true)
      return;
    try {
      final details = await PlayInstallReferrer.installReferrer.timeout(
        const Duration(seconds: 10),
      );
      LocalStorageService.to.write(_kInstallReferrerChecked, true);
      final uri = installReferrerUri(details.installReferrer);
      if (uri == null) return;
      LoggerService.to.info('[DeepLink] Install referrer link: $uri');
      _handleUri(uri, isColdStart: true);
      // Home may have loaded already (it resumes pending links on load); then open the content now.
      if (_homeReady) resumePendingNavigation();
    } catch (e) {
      // Not from Play (sideloaded / debug), no Play Store, or Play didn't answer: try again next launch.
      LoggerService.to.warning('[DeepLink] install referrer unavailable: $e');
    }
  }

  /// content_type (backend store redirect) -> path segment of the shared link.
  static const _typePaths = <String, String>{
    'buy_vehicle': 'vehicle',
    'vehicle': 'vehicle',
    'approved_vehicle': 'approved-vehicle',
    'live_auction': 'auction',
    'upcoming_auction': 'auction',
    'closed_auction': 'auction',
    'auction_vehicle': 'auction-vehicle',
    'referral': 'referral',
    'referral_dashboard': 'referral',
  };

  static final _safeSegment = RegExp(r'^[A-Za-z0-9_-]{1,64}$');

  /// The Play install referrer as the shared link it came from, or null for any other install.
  ///
  /// Website /open page: `ref=VB1&content=vehicle%2FBSVEH1` -> https://www.vahaanbazar.com/open/vehicle/BSVEH1?ref=VB1
  /// Backend store redirect: `ref=VB1&content_type=buy_vehicle&content_id=BSVEH1` -> the same link.
  @visibleForTesting
  static Uri? installReferrerUri(String? referrer) {
    if (referrer == null || referrer.trim().isEmpty) return null;
    final Map<String, String> q;
    try {
      q = Uri.splitQueryString(referrer);
    } catch (_) {
      return null;
    }
    List<String> path;
    if ((q['content'] ?? '').isNotEmpty) {
      path = q['content']!.split('/').where((s) => s.isNotEmpty).toList();
    } else if (_typePaths.containsKey(q['content_type'])) {
      path = [
        _typePaths[q['content_type']]!,
        if ((q['content_id'] ?? '').isNotEmpty) q['content_id']!,
      ];
    } else {
      return null; // organic install, ad campaign, etc.
    }
    if (path.isEmpty || path.length > 2 || !path.every(_safeSegment.hasMatch))
      return null;
    final known =
        _pathTypes.containsKey(path.first) || path.first == 'referral';
    if (!known || (path.first != 'referral' && path.length < 2)) return null;
    final ref = q['ref'] ?? '';
    return Uri(
      scheme: 'https',
      host: 'www.vahaanbazar.com',
      pathSegments: ['open', ...path],
      queryParameters: _safeSegment.hasMatch(ref) ? {'ref': ref} : null,
    );
  }

  void _persistPending({String? ref, String? contentType, String? contentId}) {
    if (ref != null && ref.isNotEmpty) {
      LocalStorageService.to.write(_kPendingRef, ref);
      // If the login screen is already open, fill its referral field now.
      if (Get.isRegistered<AuthController>()) {
        Get.find<AuthController>().prefillReferralFromDeepLink();
      }
    }
    if (contentType != null) {
      LocalStorageService.to.write(_kPendingContentType, contentType);
    }
    if (contentId != null) {
      LocalStorageService.to.write(_kPendingContentId, contentId);
    }
  }

  /// A push was tapped: open its content now when home is up and the user is
  /// logged in; otherwise keep it, and resumePendingNavigation() opens it once
  /// home has loaded (cold start from the push, or after logging in).
  Future<void> openFromPush(String contentType, String contentId) async {
    final userId = await SecureStorageService.to.read(StorageKeys.userId);
    if (!_homeReady || userId == null || userId.isEmpty) {
      _persistPending(contentType: contentType, contentId: contentId);
      return;
    }
    await _openContent(contentType, contentId);
  }

  /// Opens a buy/approved vehicle by id, or the auction module (plan check
  /// included), from inside the app — e.g. a link in a Vaani chat reply.
  Future<void> openContent(String contentType, String contentId) =>
      _openContent(contentType, contentId);

  Future<void> _openContent(String contentType, String contentId) async {
    switch (contentType) {
      case 'buy_vehicle':
      case 'vehicle': // stored by older builds
        _navigateToVehicle(contentId);
        break;
      case 'approved_vehicle':
        await _navigateToApprovedVehicle(contentId);
        break;
      case approvedVehiclesSection:
        await openApprovedVehicles(AppRoutes.approvedVehicleBuySell);
        break;
      case 'live_auction':
      case 'upcoming_auction':
      case 'closed_auction':
      case 'auction_vehicle':
        if (contentId.startsWith('SVH')) {
          await _navigateToSalvageVehicle(contentId);
          break;
        }
        await _navigateToAuctionModule();
        break;
    }
  }

  void _navigateToVehicle(String vehicleId) {
    // Navigate to buy vehicle detail screen
    // The buy vehicle detail screen reads vehicle id from Get.arguments
    Get.toNamed(
      AppRoutes.buyVehicleDetail,
      arguments: {'sb_vehicle_id': vehicleId, 'from_deep_link': true},
    );
  }

  /// Loads the shared approved vehicle by id and opens its detail screen.
  /// Approved vehicles open only with the Gold plan (SUBT001 / PLAN001), so a
  /// shared link keeps the same rule: anyone else sees the locked message.
  Future<void> _navigateToApprovedVehicle(String approvedVehicleId) async {
    final userId = await SecureStorageService.to.read(StorageKeys.userId);
    if (userId == null || userId.isEmpty) return; // pending is kept for login
    if (!await ensureApprovedVehicleAccess()) return;
    try {
      final listing = await ApprovedVehicleRepositoryImpl()
          .getListingByVehicleId(
            userId: userId,
            approvedVehicleId: approvedVehicleId,
          );
      if (listing == null) {
        CustomSnackbar.show(
          message: 'This vehicle is no longer available',
          type: SnackbarType.info,
        );
        Get.toNamed(AppRoutes.approvedVehicleBuySell);
        return;
      }
      Get.toNamed(
        AppRoutes.approvedVehicleDetail,
        arguments: {'listing': listing},
      );
    } catch (e) {
      LoggerService.to.error('[DeepLink] approved vehicle open failed: $e');
      CustomSnackbar.show(
        message: 'Could not open the shared vehicle',
        type: SnackbarType.error,
      );
    }
  }

  /// A shared salvage vehicle (SVH...) opens its page, behind the salvage add-on like every salvage entry.
  Future<void> _navigateToSalvageVehicle(String vehicleId) async {
    final userId = await SecureStorageService.to.read(StorageKeys.userId);
    if (userId == null || userId.isEmpty) return; // pending is kept for login
    if (!await ensureModuleAccess(PlanAddonCode.salvageAuction)) return;
    Get.toNamed(
      AppRoutes.salvageVehicleDetail,
      arguments: {'vehicle_id': vehicleId},
    );
  }

  /// Auction links follow the same rule as every auction entry (SUBT001):
  /// subscribed -> auction module, otherwise -> choose a plan.
  Future<void> _navigateToAuctionModule() async {
    final userId = await SecureStorageService.to.read(StorageKeys.userId);
    if (userId == null || userId.isEmpty) return; // pending is kept for login
    // The Auction Zone always opens; without a plan its modules show locked and offer the plans.
    Get.toNamed(AppRoutes.auctionType);
  }

  /// Call from HomeController / MainShellController after login to
  /// handle any cold-start deep links that couldn't navigate immediately.
  void resumePendingNavigation() {
    _homeReady = true;
    final contentType = LocalStorageService.to.read<String>(
      _kPendingContentType,
    );
    final contentId = LocalStorageService.to.read<String>(_kPendingContentId);
    if (contentType == null ||
        contentType == 'referral_dashboard' ||
        contentType == 'referral' ||
        contentId == null ||
        contentId.isEmpty) {
      return;
    }
    LocalStorageService.to.remove(_kPendingContentType);
    LocalStorageService.to.remove(_kPendingContentId);
    // Delay slightly to ensure the widget tree is fully built
    Future.delayed(const Duration(milliseconds: 300), () {
      _openContent(contentType, contentId);
    });
  }
}

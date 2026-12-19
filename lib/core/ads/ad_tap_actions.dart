import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../features/main_shell/controllers/main_shell_controller.dart';
import '../../routes/app_routes.dart';
import '../constants/app_assets.dart';
import '../constants/app_colors.dart';
import '../design_system/design_system.dart';
import '../design_system/organisms/app_bottom_nav_bar.dart';
import '../extensions/context_extensions.dart';
import '../network/network_service.dart';
import '../services/guest_session.dart';
import '../services/gps_location_service.dart';
import '../storage/secure_storage_service.dart';
import '../storage/storage_keys.dart';

/// Ad taps that are not plain navigation. Every ad banner (home and listings) asks [handle] first and falls back to
/// its own internal-screen / external-URL handling when it returns false.
///
/// - `redirect_type = lead_capture` (e.g. RTO services, bus insurance): nothing opens. The user is filed in the CRM
///   Leads inbox (`POST /api/v1/dashboard/ad-lead`) and sees a "we will call you back" sheet.
/// - `internal_screen` with `/rewards` (Refer & Earn): switches to the Rewards tab of the main shell.
///
/// Every other tap is also reported (fire-and-forget) to `POST /api/v1/dashboard/ad-tap` so the advertiser company
/// gets the user as an ad lead; lead_capture taps are not, because ad-lead already records them.
class AdTapActions {
  AdTapActions._();

  static const leadCapture = 'lead_capture';
  static const _adLeadPath = '/api/v1/dashboard/ad-lead';
  static const _adTapPath = '/api/v1/dashboard/ad-tap';

  /// `kind` values for [recordTap].
  static const kindAdvertisement = 'advertisement';
  static const kindFlashAd = 'flash_ad';

  static bool _busy = false;

  /// True when the tap was handled here.
  static Future<bool> handle({
    required int adId,
    required String redirectType,
    required String redirectValue,
    String surface = '',
  }) async {
    if (redirectType == leadCapture) {
      await requestCallBack(adId: adId, service: redirectValue);
      return true;
    }
    unawaited(recordTap(kind: kindAdvertisement, adId: adId, surface: surface));
    if (redirectType == 'internal_screen' &&
        redirectValue.trim() == AppRoutes.rewards) {
      openRewardsTab();
      return true;
    }
    return false;
  }

  /// Rewards is a tab of the main shell, not a pushed screen.
  static void openRewardsTab() {
    final shell = Get.isRegistered<MainShellController>()
        ? Get.find<MainShellController>()
        : Get.put(MainShellController(), permanent: true);
    shell.onTabTapped(BottomNavTab.rewards.index);
  }

  static Future<void> requestCallBack({
    required int adId,
    required String service,
  }) async {
    if (_busy) return; // a double tap must not file two requests
    _busy = true;
    try {
      final userId = await SecureStorageService.to.read(StorageKeys.userId);
      final ok = await _post(adId, userId);
      if (ok) {
        await _showThanks(service);
      } else {
        CustomSnackbar.show(
          message: appL10n.adLeadFailed,
          type: SnackbarType.error,
        );
      }
    } finally {
      _busy = false;
    }
  }

  /// Files the tap as an ad lead for the advertiser. Never throws and never shows anything to the user, so
  /// callers do not await it before opening the ad's target. Skipped for browse-only guests (no phone number to
  /// call back, and the server's 403 would pop the sign-in prompt) and when no user id is stored.
  static Future<void> recordTap({
    required String kind,
    required int adId,
    String surface = '',
  }) async {
    try {
      if (GuestSession.isGuest) return;
      final userId = await SecureStorageService.to.read(StorageKeys.userId);
      if (userId == null || userId.isEmpty) return;
      final pos = await GpsLocationService.to.knownPosition();
      await NetworkService.to.post(
        _adTapPath,
        data: {
          'user_id': userId,
          'kind': kind,
          'ad_id': adId,
          if (surface.isNotEmpty) 'surface': surface,
          if (pos != null) 'latitude': pos.latitude,
          if (pos != null) 'longitude': pos.longitude,
        },
      );
    } catch (e) {
      debugPrint('ad-tap failed: $e');
    }
  }

  static Future<bool> _post(int adId, String? userId) async {
    if (userId == null || userId.isEmpty) return false;
    try {
      final pos = await GpsLocationService.to.knownPosition();
      final response = await NetworkService.to.post(
        _adLeadPath,
        data: {
          'user_id': userId,
          'advertisement_id': adId,
          if (pos != null) 'latitude': pos.latitude,
          if (pos != null) 'longitude': pos.longitude,
        },
      );
      final raw = response.data;
      return raw is Map && raw['status'] == 'success';
    } on DioException catch (e) {
      debugPrint('ad-lead failed: ${e.response?.data ?? e.message}');
      return false;
    }
  }

  static Future<void> _showThanks(String service) {
    return Get.dialog(
      _CallBackDialog(service: service.trim()),
      barrierColor: Colors.black.withValues(alpha: 0.55),
    );
  }
}

/// "We will call you back" confirmation: a centred card in the app theme (brand-red gradient header with the
/// contact-us illustration overlapping it, a green "request received" chip, the service highlighted, and the
/// standard 140 x 36 gradient Okay button used by the app's other dialogs).
class _CallBackDialog extends StatelessWidget {
  final String service;
  const _CallBackDialog({required this.service});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final headerHeight = 96.h;
    final avatar = 112.w;

    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: EdgeInsets.symmetric(horizontal: 28.w),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20.r),
          boxShadow: [
            BoxShadow(
              color: AppColors.primaryDark.withValues(alpha: 0.25),
              blurRadius: 24,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // ── Header: brand gradient, decorative rings, illustration overlapping the edge ──
            SizedBox(
              height: headerHeight + avatar / 2,
              child: Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.topCenter,
                children: [
                  Container(
                    height: headerHeight,
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [AppColors.ctaGradientStart, AppColors.ctaGradientEnd],
                      ),
                    ),
                  ),
                  Positioned(
                    top: -28.h,
                    right: -22.w,
                    child: _Ring(size: 96.w, opacity: 0.12),
                  ),
                  Positioned(
                    top: 34.h,
                    left: -30.w,
                    child: _Ring(size: 70.w, opacity: 0.10),
                  ),
                  Positioned(
                    top: 14.h,
                    left: 20.w,
                    child: Icon(Icons.phone_in_talk_rounded,
                        size: 18.r, color: Colors.white.withValues(alpha: 0.55)),
                  ),
                  Positioned(
                    top: 18.h,
                    right: 26.w,
                    child: Icon(Icons.support_agent_rounded,
                        size: 18.r, color: Colors.white.withValues(alpha: 0.55)),
                  ),
                  Positioned(
                    top: headerHeight - avatar / 2,
                    child: Container(
                      width: avatar,
                      height: avatar,
                      padding: EdgeInsets.all(12.r),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.white,
                        border: Border.all(color: Colors.white, width: 4),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.12),
                            blurRadius: 12,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Container(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: AppColors.primary.withValues(alpha: 0.08),
                        ),
                        padding: EdgeInsets.all(8.r),
                        child: Image.asset(AppAssets.contactUs, fit: BoxFit.contain),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(22.w, 12.h, 22.w, 20.h),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // ── Status chip ──
                  Container(
                    padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 4.h),
                    decoration: BoxDecoration(
                      color: AppColors.successBackground,
                      borderRadius: BorderRadius.circular(20.r),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.check_circle_rounded, size: 13.r, color: AppColors.successDark),
                        SizedBox(width: 5.w),
                        Text(
                          l10n.adLeadRequestReceived,
                          style: TextStyle(
                            fontFamily: 'Montserrat',
                            fontSize: 11.sp,
                            fontWeight: FontWeight.w700,
                            color: AppColors.successDark,
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(height: 10.h),
                  Text(
                    l10n.adLeadThanksTitle,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: 'Montserrat',
                      fontSize: 17.sp,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  if (service.isNotEmpty) ...[
                    SizedBox(height: 10.h),
                    Container(
                      padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 6.h),
                      decoration: BoxDecoration(
                        color: AppColors.primary.withValues(alpha: 0.07),
                        borderRadius: BorderRadius.circular(10.r),
                        border: Border.all(color: AppColors.primary.withValues(alpha: 0.18)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.verified_rounded, size: 14.r, color: AppColors.primary),
                          SizedBox(width: 6.w),
                          Flexible(
                            child: Text(
                              service,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontFamily: 'Montserrat',
                                fontSize: 12.sp,
                                fontWeight: FontWeight.w600,
                                color: AppColors.primary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  SizedBox(height: 10.h),
                  Text(
                    service.isEmpty ? l10n.adLeadThanksBodyGeneric : l10n.adLeadThanksBody(service),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: 'Plus Jakarta Sans',
                      fontSize: 13.sp,
                      height: 1.45,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  SizedBox(height: 20.h),
                  GradientButton.filled(
                    text: l10n.adLeadOk,
                    width: 140.w,
                    height: 36.h,
                    onPressed: () => Get.back(),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Ring extends StatelessWidget {
  final double size;
  final double opacity;
  const _Ring({required this.size, required this.opacity});

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white.withValues(alpha: opacity), width: 10),
        ),
      );
}

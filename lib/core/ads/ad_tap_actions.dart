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
import '../storage/secure_storage_service.dart';
import '../storage/storage_keys.dart';

/// Ad taps that are not plain navigation. Every ad banner (home and listings) asks [handle] first and falls back to
/// its own internal-screen / external-URL handling when it returns false.
///
/// - `redirect_type = lead_capture` (e.g. RTO services, bus insurance): nothing opens. The user is filed in the CRM
///   Leads inbox (`POST /api/v1/dashboard/ad-lead`) and sees a "we will call you back" sheet.
/// - `internal_screen` with `/rewards` (Refer & Earn): switches to the Rewards tab of the main shell.
class AdTapActions {
  AdTapActions._();

  static const leadCapture = 'lead_capture';
  static const _adLeadPath = '/api/v1/dashboard/ad-lead';

  static bool _busy = false;

  /// True when the tap was handled here.
  static Future<bool> handle({
    required int adId,
    required String redirectType,
    required String redirectValue,
  }) async {
    if (redirectType == leadCapture) {
      await requestCallBack(adId: adId, service: redirectValue);
      return true;
    }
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

  static Future<bool> _post(int adId, String? userId) async {
    if (userId == null || userId.isEmpty) return false;
    try {
      final response = await NetworkService.to.post(
        _adLeadPath,
        data: {'user_id': userId, 'advertisement_id': adId},
      );
      final raw = response.data;
      return raw is Map && raw['status'] == 'success';
    } on DioException catch (e) {
      debugPrint('ad-lead failed: ${e.response?.data ?? e.message}');
      return false;
    }
  }

  static Future<void> _showThanks(String service) {
    return Get.bottomSheet(
      _CallBackSheet(service: service.trim()),
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
    );
  }
}

class _CallBackSheet extends StatelessWidget {
  final String service;
  const _CallBackSheet({required this.service});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return SafeArea(
      top: false,
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20.r)),
        ),
        padding: EdgeInsets.fromLTRB(24.w, 10.h, 24.w, 20.h),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40.w,
              height: 4.h,
              decoration: BoxDecoration(
                color: AppColors.grey300,
                borderRadius: BorderRadius.circular(2.r),
              ),
            ),
            SizedBox(height: 16.h),
            Image.asset(AppAssets.contactUs, height: 140.h, fit: BoxFit.contain),
            SizedBox(height: 16.h),
            Text(
              l10n.adLeadThanksTitle,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Montserrat',
                fontSize: 18.sp,
                fontWeight: FontWeight.w700,
                color: AppColors.black,
              ),
            ),
            SizedBox(height: 8.h),
            Text(
              service.isEmpty
                  ? l10n.adLeadThanksBodyGeneric
                  : l10n.adLeadThanksBody(service),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Montserrat',
                fontSize: 13.sp,
                height: 1.45,
                color: AppColors.grey500,
              ),
            ),
            SizedBox(height: 20.h),
            PrimaryButton(
              text: l10n.adLeadOk,
              width: double.infinity,
              onPressed: () => Get.back(),
            ),
          ],
        ),
      ),
    );
  }
}

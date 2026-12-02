import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../routes/app_routes.dart';
import '../extensions/context_extensions.dart';
import '../network/endpoints/api_endpoints.dart';
import '../network/network_service.dart';
import '../storage/local_storage_service.dart';
import '../storage/secure_storage_service.dart';
import '../storage/storage_keys.dart';
import 'logger_service.dart';

/// Browsing without an account (App Store guideline 5.1.1(v)).
///
/// A person who skips sign-in gets a browse-only token from
/// `POST /api/v2/auth/guest-session`. It belongs to one shared, data-free guest
/// user on the server, so every listing screen works unchanged. Account actions
/// (bid, pay, wishlist, sell, profile, ...) call [requireSignIn] first; the
/// server also answers the guest with 403 "Please sign in to continue" on those
/// endpoints, which [NetworkService] turns into the same sign-in prompt.
class GuestSession {
  GuestSession._();

  /// True while the app is using the shared guest token (not a person's account).
  static bool get isGuest {
    try {
      return LocalStorageService.to.getBool(StorageKeys.isGuest);
    } catch (_) {
      return false;
    }
  }

  /// Gets a guest token and stores it like a normal login. True on success.
  static Future<bool> start() async {
    try {
      final res = await NetworkService.to.post(ApiEndpoints.guestSession);
      final body = res.data;
      final data = body is Map ? body['data'] : null;
      final token = data is Map ? data['token'] as String? : null;
      if (token == null || token.isEmpty) return false;
      final storage = SecureStorageService.to;
      await Future.wait([
        storage.write(StorageKeys.authToken, token),
        storage.write(StorageKeys.userId, '${data!['user_id'] ?? ''}'),
        storage.write(StorageKeys.userType, '${data['user_type'] ?? 'CUSTOMER'}'),
        // A guest is never sent to Complete Profile.
        storage.write(StorageKeys.profileCompleted, 'true'),
      ]);
      LocalStorageService.to.setBool(StorageKeys.isGuest, true);
      return true;
    } catch (e) {
      LoggerService.to.error('GuestSession.start failed: $e');
      return false;
    }
  }

  /// Called when a person signs in: the stored token is now theirs.
  static void end() {
    try {
      LocalStorageService.to.setBool(StorageKeys.isGuest, false);
    } catch (_) {}
  }

  /// Starts a guest session and opens the home screen ("Explore without signing in").
  static Future<bool> browseAsGuest() async {
    final ok = await start();
    if (ok) Get.offAllNamed(AppRoutes.home);
    return ok;
  }

  /// True when the person is signed in. For a guest, shows the sign-in prompt and returns false.
  static bool requireSignIn() {
    if (!isGuest) return true;
    promptSignIn();
    return false;
  }

  static bool _sheetOpen = false;

  /// Bottom sheet: "Sign in to continue" with Sign in / Not now.
  static void promptSignIn() {
    if (_sheetOpen || Get.isBottomSheetOpen == true) return;
    final context = Get.context;
    if (context == null) return;
    _sheetOpen = true;
    Get.bottomSheet(
      SafeArea(
        child: Container(
          key: const Key('guestSignInSheet'),
          padding: EdgeInsets.fromLTRB(20.w, 20.h, 20.w, 16.h),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            borderRadius: BorderRadius.vertical(top: Radius.circular(20.r)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                context.l10n.guestSignInTitle,
                style: TextStyle(
                  fontFamily: 'Montserrat',
                  fontSize: 17.sp,
                  fontWeight: FontWeight.w700,
                ),
              ),
              SizedBox(height: 8.h),
              Text(
                context.l10n.guestSignInBody,
                style: TextStyle(fontFamily: 'Montserrat', fontSize: 13.sp),
              ),
              SizedBox(height: 18.h),
              ElevatedButton(
                key: const Key('guestSignInButton'),
                onPressed: () {
                  Get.back();
                  Get.toNamed(AppRoutes.loginWithOtp);
                },
                child: Text(context.l10n.signIn),
              ),
              TextButton(
                onPressed: () => Get.back(),
                child: Text(context.l10n.notNow),
              ),
            ],
          ),
        ),
      ),
      isScrollControlled: true,
    ).whenComplete(() => _sheetOpen = false);
  }
}


/// Shown instead of account-only screens (Profile, Rewards) while browsing as a guest.
class GuestSignInPanel extends StatelessWidget {
  const GuestSignInPanel({super.key});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 28.w),
        child: Column(
          key: const Key('guestSignInPanel'),
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.account_circle_outlined, size: 64.r, color: Colors.grey),
            SizedBox(height: 14.h),
            Text(
              context.l10n.guestSignInTitle,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Montserrat',
                fontSize: 17.sp,
                fontWeight: FontWeight.w700,
              ),
            ),
            SizedBox(height: 8.h),
            Text(
              context.l10n.guestSignInBody,
              textAlign: TextAlign.center,
              style: TextStyle(fontFamily: 'Montserrat', fontSize: 13.sp),
            ),
            SizedBox(height: 18.h),
            ElevatedButton(
              key: const Key('guestPanelSignIn'),
              onPressed: () => Get.toNamed(AppRoutes.loginWithOtp),
              child: Text(context.l10n.signIn),
            ),
          ],
        ),
      ),
    );
  }
}


/// On account-only screens (my bids, wishlist, wallet, sell form, notifications, ...): a guest is
/// sent to sign in instead.
class SignInRequiredMiddleware extends GetMiddleware {
  @override
  RouteSettings? redirect(String? route) =>
      GuestSession.isGuest ? const RouteSettings(name: AppRoutes.loginWithOtp) : null;
}

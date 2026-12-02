import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:vahaan_mobile_2_0/core/services/guest_session.dart';
import 'package:vahaan_mobile_2_0/core/storage/local_storage_service.dart';
import 'package:vahaan_mobile_2_0/core/storage/storage_keys.dart';
import 'package:vahaan_mobile_2_0/routes/app_routes.dart';

/// Browsing without an account (App Store 5.1.1(v)): a guest is sent to sign in
/// on account-only screens; a signed-in person is not.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    final dir = await Directory.systemTemp.createTemp('guest_session_test');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (call) async => dir.path,
        );
    await LocalStorageService.initialize();
  });

  test('a guest is redirected to sign in on account-only routes', () {
    LocalStorageService.to.setBool(StorageKeys.isGuest, true);
    expect(GuestSession.isGuest, isTrue);
    expect(
      SignInRequiredMiddleware().redirect(AppRoutes.myBids)?.name,
      AppRoutes.loginWithOtp,
    );
  });

  test('signing in ends the guest session and lifts the redirect', () {
    LocalStorageService.to.setBool(StorageKeys.isGuest, true);
    GuestSession.end();
    expect(GuestSession.isGuest, isFalse);
    expect(SignInRequiredMiddleware().redirect(AppRoutes.myBids), isNull);
    expect(GuestSession.requireSignIn(), isTrue);
  });

  test('guest flag defaults to signed-out-of-guest', () {
    Get.testMode = true;
    LocalStorageService.to.remove(StorageKeys.isGuest);
    expect(GuestSession.isGuest, isFalse);
  });
}

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:pinput/pinput.dart';
import 'package:vahaan_mobile_2_0/core/localisation/app_localizations.dart';
import 'package:vahaan_mobile_2_0/features/auth/controllers/auth_controller.dart';
import 'package:vahaan_mobile_2_0/features/auth/views/verify_otp.dart';

/// OTP auto-fill. Android reads the SMS (User Consent API); iOS fills the field from the keyboard's
/// "From Messages" suggestion, which needs a one-time-code field that keeps its focus.
Future<AuthController> _pump(WidgetTester tester, {Size size = const Size(375, 812)}) async {
  tester.view.physicalSize = size * 2;
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  Get.reset();
  final controller = Get.put(AuthController());
  await tester.pumpWidget(ScreenUtilInit(
    designSize: const Size(375, 812),
    builder: (_, __) => GetMaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: const VerifyOTP(),
    ),
  ));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
  return controller;
}

void main() {
  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    Get.reset();
  });

  testWidgets('iOS: one-time-code field, focused on open, no Android SMS reader', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    final c = await _pump(tester);
    final pin = tester.widget<Pinput>(find.byType(Pinput));
    expect(pin.autofillHints, contains(AutofillHints.oneTimeCode));
    expect(pin.smsRetriever, isNull);
    expect(pin.focusNode, same(c.otpFocusNode));
    expect(c.otpFocusNode.hasFocus, isTrue); // keyboard up, so the suggestion can show
    expect(tester.widget<EditableText>(find.byType(EditableText)).autofillHints, contains(AutofillHints.oneTimeCode));
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('the OTP field keeps its focus when the screen rebuilds (keyboard opening)', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    final c = await _pump(tester);
    tester.view.viewInsets = const FakeViewPadding(bottom: 600); // keyboard opens -> MediaQuery changes -> rebuild
    addTearDown(tester.view.resetViewInsets);
    await tester.pump();
    final pin = tester.widget<Pinput>(find.byType(Pinput));
    expect(pin.focusNode, same(c.otpFocusNode));
    expect(c.otpFocusNode.hasFocus, isTrue);

    // Text iOS puts in the field lands in the controller (5 digits: 6 would start verifying online).
    await tester.enterText(find.byType(EditableText), '48291');
    await tester.pump();
    expect(c.otpController.text, '48291');
    expect(c.otpText.value, '48291');
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('Android keeps the SMS reader', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    await _pump(tester);
    expect(tester.widget<Pinput>(find.byType(Pinput)).smsRetriever, isNotNull);
    debugDefaultTargetPlatformOverride = null;
  });
}

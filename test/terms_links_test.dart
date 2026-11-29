// ignore_for_file: depend_on_referenced_packages
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:url_launcher_platform_interface/url_launcher_platform_interface.dart';
import 'package:vahaan_mobile_2_0/core/constants/legal_links.dart';
import 'package:vahaan_mobile_2_0/core/localisation/app_localizations.dart';
import 'package:vahaan_mobile_2_0/features/subscription/controllers/subscription_controller.dart';
import 'package:vahaan_mobile_2_0/features/subscription/models/subscription_plan.dart';
import 'package:vahaan_mobile_2_0/features/subscription/views/subscription_screen.dart';
import 'package:vahaan_mobile_2_0/theme/theme_config.dart';

/// Every "Terms & Conditions" / "T&C" mention opens the website's terms page.
class _FakeLauncher extends UrlLauncherPlatform {
  final opened = <String>[];

  @override
  // ignore: invalid_override, type_annotate_public_apis
  get linkDelegate => null;

  @override
  Future<bool> canLaunch(String url) async => true;

  @override
  Future<bool> launchUrl(String url, LaunchOptions options) async {
    opened.add(url);
    return true;
  }

  @override
  Future<bool> supportsMode(PreferredLaunchMode mode) async => true;

  @override
  Future<bool> supportsCloseForMode(PreferredLaunchMode mode) async => false;
}

void main() {
  late _FakeLauncher launcher;
  setUp(() {
    launcher = _FakeLauncher();
    UrlLauncherPlatform.instance = launcher;
  });
  tearDown(Get.reset);

  Widget app(Widget home) => ScreenUtilInit(
        designSize: const Size(375, 812),
        builder: (_, __) => GetMaterialApp(
          theme: ThemeConfig.lightTheme,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(body: home),
        ),
      );

  test('the terms page is the website page', () {
    expect(LegalLinks.termsAndConditions, 'https://www.vahaanbazar.com/terms-and-conditions');
  });

  testWidgets('the T&C link opens the website terms page', (tester) async {
    await tester.pumpWidget(app(const Center(child: TermsAndConditionsLink())));
    await tester.tap(find.text('Terms & Conditions'));
    await tester.pump();
    expect(launcher.opened, ['https://www.vahaanbazar.com/terms-and-conditions']);
  });

  testWidgets('refundable deposit: "As per T&C" and the footnote link open the terms', (tester) async {
    final controller = SubscriptionController(subscriptionSource: 'SUBT008')
      ..plans.assignAll([
        const SubscriptionPlan(
          typeCode: 'SUBT008',
          planCode: 'DEP1',
          name: 'Auction Deposit ₹10,000',
          price: 10000,
          displayOrder: 1,
          status: 'active',
          featDescription: '',
          planMetric: 'amount',
          planMetricValue: '100000',
        ),
      ])
      ..isLoading.value = false;

    await tester.pumpWidget(app(SubscriptionPlanBody(controller: controller, subscriptionSource: 'SUBT008')));
    await tester.pump();
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('As per T&C'));
    await tester.pump();
    await tester.tap(find.text('Terms & Conditions'));
    await tester.pump();
    expect(launcher.opened, List.filled(2, 'https://www.vahaanbazar.com/terms-and-conditions'));
  });
}

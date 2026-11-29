import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:vahaan_mobile_2_0/core/design_system/templates/app_layout.dart';
import 'package:vahaan_mobile_2_0/core/localisation/app_localizations.dart';
import 'package:vahaan_mobile_2_0/features/main_shell/controllers/main_shell_controller.dart';
import 'package:vahaan_mobile_2_0/features/subscription/controllers/subscription_controller.dart';
import 'package:vahaan_mobile_2_0/features/subscription/models/subscription_plan.dart';
import 'package:vahaan_mobile_2_0/features/subscription/views/subscription_screen.dart';
import 'package:vahaan_mobile_2_0/theme/theme_config.dart';

/// The plan list should show four plans (Gold, Silver, Bronze, Monthly) on one
/// phone screen without scrolling; a fifth plan may scroll.
void main() {
  SubscriptionPlan plan(String name, double price, String days) => SubscriptionPlan(
        typeCode: 'SUBT001',
        planCode: 'P$name',
        name: name,
        price: price,
        displayOrder: 0,
        status: 'active',
        featDescription: 'Access to all live auctions',
        planMetric: 'days',
        planMetricValue: days,
        supportLabel: 'Premium Support',
      );

  final fourPlans = [
    plan('Gold', 1999, '365'),
    plan('Silver', 1499, '180'),
    plan('Bronze', 999, '90'),
    plan('Monthly', 399, '30'),
  ];

  // Logical screen sizes with their safe-area insets (top notch, bottom home bar).
  // Small phones (iPhone SE, 667pt tall) still scroll for the 4th plan.
  const phones = <String, (Size, EdgeInsets)>{
    'iPhone 15': (Size(393, 852), EdgeInsets.only(top: 59, bottom: 34)),
    'iPhone 13 mini': (Size(375, 812), EdgeInsets.only(top: 50, bottom: 34)),
    'Android 1080x2400 @2.75': (Size(393, 873), EdgeInsets.only(top: 24, bottom: 16)),
  };

  for (final entry in phones.entries) {
    final (size, insets) = entry.value;

    testWidgets('four plans fit on one screen: ${entry.key}', (tester) async {
      tester.view.physicalSize = size * 3;
      tester.view.devicePixelRatio = 3;
      tester.view.padding = FakeViewPadding(top: insets.top * 3, bottom: insets.bottom * 3);
      addTearDown(tester.view.reset);

      final controller = SubscriptionController(subscriptionSource: 'SUBT001')
        ..plans.assignAll(fourPlans)
        ..isLoading.value = false;
      Get.put(MainShellController()); // AppLayout's bottom nav bar, as on the real screen
      addTearDown(Get.reset);

      await tester.pumpWidget(ScreenUtilInit(
        designSize: const Size(375, 812),
        builder: (_, __) => GetMaterialApp(
          theme: ThemeConfig.lightTheme,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: AppLayout(
            title: 'Subscription',
            subtitle: 'Choose your subscription',
            showBack: true,
            body: SubscriptionPlanBody(controller: controller, subscriptionSource: 'SUBT001'),
          ),
        ),
      ));
      await tester.pump(const Duration(milliseconds: 300));
      final error = tester.takeException();
      if (error is Error) debugPrint('${error.stackTrace}');
      expect(error, isNull);

      final list = tester.getRect(find.byType(ListView));
      expect(find.text('Monthly'), findsOneWidget,
          reason: 'the 4th plan is not even built: it is below the fold');
      final last = tester.getRect(find.text('Monthly'));
      // The last plan's card bottom: walk up to the card's GestureDetector.
      final card = find.ancestor(of: find.text('Monthly'), matching: find.byType(GestureDetector)).first;
      final cardRect = tester.getRect(card);
      // ignore: avoid_print
      print('${entry.key}: list ${list.top.toStringAsFixed(0)}-${list.bottom.toStringAsFixed(0)}, '
          'card height ${cardRect.height.toStringAsFixed(0)}, 4th card bottom ${cardRect.bottom.toStringAsFixed(0)}');
      expect(last.top, greaterThanOrEqualTo(list.top));
      expect(cardRect.bottom, lessThanOrEqualTo(list.bottom),
          reason: '4th plan card must be fully visible without scrolling');
    });
  }
}

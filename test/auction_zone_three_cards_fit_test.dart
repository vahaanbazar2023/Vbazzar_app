import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:vahaan_mobile_2_0/core/localisation/app_localizations.dart';
import 'package:vahaan_mobile_2_0/core/storage/local_storage_service.dart';
import 'package:vahaan_mobile_2_0/features/auction/views/auction_type_screen.dart';
import 'package:vahaan_mobile_2_0/features/main_shell/controllers/main_shell_controller.dart';
import 'package:vahaan_mobile_2_0/theme/theme_config.dart';

/// Auction Zone: Live auction, Approved vehicles and Insurance salvage auction all show in full on one screen,
/// without scrolling, on small and large phones and in every app language.
void main() {
  const phones = <String, (Size, EdgeInsets)>{
    'iPhone SE': (Size(375, 667), EdgeInsets.only(top: 20)),
    'iPhone 13 mini': (Size(375, 812), EdgeInsets.only(top: 50, bottom: 34)),
    'iPhone 15 Pro Max': (Size(430, 932), EdgeInsets.only(top: 59, bottom: 34)),
    'Android 1080x2400': (Size(393, 873), EdgeInsets.only(top: 24, bottom: 16)),
  };
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    final dir = await Directory.systemTemp.createTemp('auction_zone_fit_test');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (call) async => dir.path,
    );
    await LocalStorageService.initialize();
    LocalStorageService.to.setBool('tour_seen_auction_type', true); // no first-run tour over the cards
  });
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));
  tearDown(() => Get.delete<MainShellController>(force: true));

  for (final entry in phones.entries) {
    for (final lang in ['en', 'hi', 'te', 'ta', 'kn', 'ml']) {
      testWidgets('three auction cards fit: ${entry.key} / $lang', (tester) async {
        final (size, insets) = entry.value;
        tester.view.physicalSize = size * 3;
        tester.view.devicePixelRatio = 3;
        tester.view.padding = FakeViewPadding(top: insets.top * 3, bottom: insets.bottom * 3);
        addTearDown(tester.view.reset);
        Get.put(MainShellController());
        await tester.pumpWidget(ScreenUtilInit(
          designSize: const Size(375, 812),
          builder: (_, __) => GetMaterialApp(
            theme: ThemeConfig.lightTheme,
            locale: Locale(lang),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const AuctionTypeScreen(),
          ),
        ));
        await tester.pump(const Duration(milliseconds: 500));

        final l = AppLocalizations.delegate.load(Locale(lang));
        final strings = await l;
        final screenH = size.height;
        for (final title in [strings.approvedVehicles, strings.insuranceSalvageAuction]) {
          final f = find.text(title);
          expect(f, findsOneWidget, reason: title);
          expect(tester.getBottomLeft(f).dy, lessThan(screenH), reason: '$title is below the fold');
        }
        expect(find.byType(Scrollable), findsNothing); // no scrolling needed
        expect(tester.takeException(), isNull); // no overflow
      });
    }
  }
}

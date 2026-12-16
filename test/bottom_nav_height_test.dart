import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vahaan_mobile_2_0/core/design_system/organisms/app_bottom_nav_bar.dart';
import 'package:vahaan_mobile_2_0/core/localisation/app_localizations.dart';

/// The dark tab bar is 52pt. On Face ID iPhones it must not add the whole 34pt
/// home-indicator inset (that made it look oversized next to Android): only a
/// 14pt strip stays clear for the home line. Android keeps the full system inset
/// so gesture or 3-button navigation never covers the tabs.
void main() {
  Future<double> barHeight(
    WidgetTester tester,
    TargetPlatform platform,
    double bottomInset,
  ) async {
    debugDefaultTargetPlatformOverride = platform;
    tester.view.physicalSize = const Size(393, 852) * 3;
    tester.view.devicePixelRatio = 3;
    tester.view.padding = FakeViewPadding(bottom: bottomInset * 3);
    tester.view.viewPadding = FakeViewPadding(bottom: bottomInset * 3);
    addTearDown(tester.view.reset);
    try {
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: const SizedBox.expand(),
            bottomNavigationBar: AppBottomNavBar(
              currentTab: BottomNavTab.home,
              onTabSelected: (_) {},
            ),
          ),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
      return tester.getSize(find.byType(AppBottomNavBar)).height;
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  }

  testWidgets('iPhone with home indicator: 52 + 14pt, not 52 + 34pt', (
    tester,
  ) async {
    expect(await barHeight(tester, TargetPlatform.iOS, 34), 66);
  });

  testWidgets('iPhone with a home button (no inset): just the 52pt bar', (
    tester,
  ) async {
    expect(await barHeight(tester, TargetPlatform.iOS, 0), 52);
  });

  testWidgets('iPhone with a small inset keeps only that inset', (
    tester,
  ) async {
    expect(await barHeight(tester, TargetPlatform.iOS, 10), 62);
  });

  testWidgets('Android keeps the full system inset below the bar', (
    tester,
  ) async {
    expect(await barHeight(tester, TargetPlatform.android, 24), 76);
    expect(
      await barHeight(tester, TargetPlatform.android, 48),
      100,
    ); // 3-button navigation
  });
}

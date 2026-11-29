import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vahaan_mobile_2_0/core/design_system/organisms/app_bottom_nav_bar.dart';
import 'package:vahaan_mobile_2_0/core/localisation/app_localizations.dart';

/// On Face ID iPhones the bar used to add the whole 34pt home-indicator inset
/// (64 + 34 = 98pt) and looked oversized next to Android. iOS now lets the
/// indicator overlap the bar's lower edge; Android keeps the full inset so the
/// system navigation never covers the bar.
void main() {
  Future<double> barHeight(WidgetTester tester, TargetPlatform platform, double bottomInset) async {
    tester.view.physicalSize = const Size(393, 852) * 3;
    tester.view.devicePixelRatio = 3;
    tester.view.padding = FakeViewPadding(bottom: bottomInset * 3);
    addTearDown(tester.view.reset);

    await tester.pumpWidget(MaterialApp(
      theme: ThemeData(platform: platform),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: const SizedBox.expand(),
        bottomNavigationBar: AppBottomNavBar(currentTab: BottomNavTab.home, onTabSelected: (_) {}),
      ),
    ));
    await tester.pump();
    expect(tester.takeException(), isNull);
    return tester.getSize(find.byType(AppBottomNavBar)).height;
  }

  testWidgets('iPhone with home indicator: about a native tab bar (82pt), not 98pt', (tester) async {
    expect(await barHeight(tester, TargetPlatform.iOS, 34), 82);
  });

  testWidgets('iPhone with a home button (no inset): unchanged 64pt', (tester) async {
    expect(await barHeight(tester, TargetPlatform.iOS, 0), 64);
  });

  testWidgets('Android keeps the full system inset below the bar', (tester) async {
    expect(await barHeight(tester, TargetPlatform.android, 24), 88);
    expect(await barHeight(tester, TargetPlatform.android, 48), 112); // 3-button navigation
  });

  testWidgets('bottomNavSystemInset never goes negative on iOS', (tester) async {
    late double inset;
    tester.view.padding = const FakeViewPadding(bottom: 10 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: ThemeData(platform: TargetPlatform.iOS),
      home: Builder(builder: (context) {
        inset = bottomNavSystemInset(context);
        return const SizedBox();
      }),
    ));
    expect(inset, 0);
  });
}

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:vahaan_mobile_2_0/core/localisation/app_localizations.dart';
import 'package:vahaan_mobile_2_0/features/festive/festive_card.dart';
import 'package:vahaan_mobile_2_0/features/festive/festive_decor.dart';
import 'package:vahaan_mobile_2_0/features/festive/festive_fall.dart';
import 'package:vahaan_mobile_2_0/features/festive/festive_gift.dart';
import 'package:vahaan_mobile_2_0/features/festive/festive_night.dart';
import 'package:vahaan_mobile_2_0/features/festive/festive_service.dart';
import 'package:vahaan_mobile_2_0/core/design_system/organisms/app_header.dart';
import 'package:vahaan_mobile_2_0/features/festive/festive_video.dart';
import 'package:vahaan_mobile_2_0/features/subscription/models/subscription_plan.dart';

Map<String, dynamic> theme(String key, {String title = 'Merry Christmas!'}) => {
  'key': key,
  'title': title,
  'message': 'Hello',
  'effect': 'snow',
  'colors': {
    'primary': '#C62828',
    'secondary': '#1B7A43',
    'accent': '#FFC928',
    'background': 'oops',
  },
  'banner_url': 'https://example.com/x.webp',
};
const offer = {
  'title': 'Special Bonus Offer!',
  'tagline': 'Pay More, Earn More & Enjoy Extra Benefits!',
  'referral_coins': 100,
  'payment_coins': 50,
  'payment_min_amount': 49,
  'plan_bonus_days': [
    {'price': 1999, 'days': 30},
    {'price': 1499, 'days': 20},
    {'price': 999, 'days': 10},
  ],
  'combo_bonus_days': [
    {'price': 2499, 'days': 45},
    {'price': 1299, 'days': 15},
  ],
  'plan_bonus_types': ['SUBT001', 'SUBT004'],
  'no_coin_types': ['SUBT008'],
  'ends_on': '2027-01-16',
};

Future<void> pump(
  WidgetTester t, {
  String lang = 'en',
  required Widget child,
}) async {
  await t.pumpWidget(
    ScreenUtilInit(
      key: UniqueKey(), // a fresh app each time, so the language really changes
      designSize: const Size(412, 917),
      builder: (_, _) => GetMaterialApp(
        locale: Locale(lang),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: SingleChildScrollView(child: child)),
      ),
    ),
  );
  await t.pump();
}

SubscriptionPlan plan(String type, num price) => SubscriptionPlan.fromJson({
  'type_code': type,
  'price': price,
  'plan_metric': 'days',
  'plan_metric_value': '90',
  'offer_bonus_days':
      5, // the API sends a number here; it used to crash the plans screen
});

void main() {
  setUp(() => FestiveService.to.apply(null));
  tearDown(Get.reset);

  testWidgets('a live theme decorates the screen behind it and moves nothing', (
    t,
  ) async {
    Future<Rect> at() async {
      await pump(
        t,
        child: const SizedBox(
          height: 500,
          child: FestiveBackdrop(
            child: Align(
              alignment: Alignment.topLeft,
              child: FestiveHat(size: 40, child: Text('Screen')),
            ),
          ),
        ),
      );
      return t.getRect(find.text('Screen'));
    }

    final plain = await at();
    expect(find.byType(Image), findsNothing);
    FestiveService.to.apply({'theme': theme('christmas')});
    expect(await at(), plain);
    expect(find.byType(Image), findsNWidgets(4)); // two corners, bottom, hat
    FestiveService.to.apply({'theme': theme('diwali')}); // not in this version
    await at();
    expect(find.byType(Image), findsNothing);
    expect(t.takeException(), isNull);
  });

  for (final (content, faded) in [(200.0, false), (900.0, true)]) {
    testWidgets('night scene on a $content high page, hidden: $faded', (
      t,
    ) async {
      FestiveService.to.apply({'theme': theme('christmas')});
      await pump(
        t,
        child: SizedBox(
          height: 500,
          child: FestiveBackdrop(
            look: FestiveLook.nightScroll,
            child: SingleChildScrollView(child: SizedBox(height: content)),
          ),
        ),
      );
      await t.pumpAndSettle();
      final scene = t.widget<AnimatedOpacity>(find.byType(AnimatedOpacity));
      expect(scene.opacity == 0, faded);
    });
  }

  testWidgets('the sleigh and house stay fully visible on a long day page', (
    t,
  ) async {
    FestiveService.to.apply({'theme': theme('christmas')});
    await pump(
      t,
      child: const SizedBox(
        height: 500,
        child: FestiveBackdrop(
          child: SingleChildScrollView(child: SizedBox(height: 900)),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(find.byType(AnimatedOpacity), findsNothing);
    expect(
      find.image(
        const AssetImage('assets/images/festive/christmas_bottom.webp'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('snow keeps falling and never blocks a tap', (t) async {
    var taps = 0;
    Widget snow() => SizedBox(
      height: 400,
      child: FestiveFall(
        effect: 'snow',
        child: TextButton(onPressed: () => taps++, child: const Text('Go')),
      ),
    );
    await pump(t, child: snow());
    await t.pump(const Duration(seconds: 60));
    expect(t.binding.hasScheduledFrame, isTrue);
    await t.tap(find.text('Go'));
    await t.drag(find.text('Go'), const Offset(80, 40));
    await t.pump(const Duration(milliseconds: 100));
    expect(taps, 1);
    expect(t.takeException(), isNull);
  });

  testWidgets('no snow when the phone asks for less motion', (t) async {
    await t.pumpWidget(
      const MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(disableAnimations: true),
          child: FestiveFall(effect: 'snow', child: Text('Still')),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(t.binding.hasScheduledFrame, isFalse);
  });

  testWidgets('category cards keep their size and gain a hat', (t) async {
    const picture = 'assets/images/png/auction.png';
    Future<void> show() => pump(
      t,
      child: const SizedBox.square(
        dimension: 120,
        child: FestiveCard(radius: 15, child: FestiveServiceImage(picture)),
      ),
    );
    await show();
    expect(find.byType(Image), findsOneWidget);
    final plain = t.getSize(find.byType(FestiveCard));
    FestiveService.to.apply({'theme': theme('christmas')});
    await t.pump();
    expect(find.byType(Image), findsNWidgets(3)); // picture, sprig, hat
    expect(t.getSize(find.byType(FestiveCard)), plain);
  });

  for (final (look, key, night) in [
    (FestiveLook.night, 'christmas', true),
    (FestiveLook.day, 'christmas', false),
    (FestiveLook.night, 'new_year', true),
    (FestiveLook.nightScroll, 'new_year', true),
    (FestiveLook.day, 'new_year', false),
    (
      FestiveLook.night,
      'diwali',
      false,
    ), // a festival this app has no pictures for
  ]) {
    testWidgets('$key on a $look screen, night: $night', (t) async {
      var taps = 0;
      await pump(
        t,
        child: SizedBox(
          height: 600,
          child: FestiveBackdrop(
            look: look,
            child: Column(
              children: [
                const AppHeader(title: 'Plans'),
                FestiveDress(
                  hat: true,
                  child: TextButton(
                    onPressed: () => taps++,
                    child: const Text('Gold'),
                  ),
                ),
                const FestiveGoldRim(child: Text('Pay')),
              ],
            ),
          ),
        ),
      );
      final card = t.getRect(find.text('Gold'));
      FestiveService.to.apply({'theme': theme(key)});
      await t.pump();
      expect(
        t.widget<Text>(find.text('Plans')).style!.color == Colors.white,
        night,
      );
      expect(t.getRect(find.text('Gold')), card);
      await t.tap(find.text('Gold'));
      expect(taps, 1);
      // garland, scene, holly and hat; else two corners and the bottom scene
      expect(
        find.byType(Image),
        findsNWidgets(
          night
              ? 4
              : key == 'diwali'
              ? 0
              : 3,
        ),
      );
      expect(t.takeException(), isNull);
    });
  }

  testWidgets('the film stays small and shows only for its own festival', (
    t,
  ) async {
    await pump(t, child: const FestiveVideo());
    expect(t.getSize(find.byType(FestiveVideo)).height, 0);
    FestiveService.to.apply({'theme': theme('diwali')}); // no film in this app
    await t.pump();
    expect(t.getSize(find.byType(FestiveVideo)).height, 0);
    FestiveService.to.apply({'theme': theme('christmas')});
    await t.pump();
    expect(find.byType(Image), findsNWidgets(4)); // film, tree, snowman, snow
    FestiveService.to.apply({'theme': theme('new_year')});
    await t.pump();
    expect(find.byType(Image), findsNWidgets(3)); // film, balloons, calendar
    expect(t.getSize(find.byType(FestiveVideo)).height, lessThan(330));
    expect(t.takeException(), isNull);
  });

  Widget gifts(ValueNotifier<int> picked) => ValueListenableBuilder(
    valueListenable: picked,
    builder: (_, now, _) => Column(
      children: [
        for (final (i, price, days) in [(0, 1999.0, 365), (1, 999.0, 90)])
          FestivePlanGift(
            typeCode: 'SUBT001',
            price: price,
            days: days,
            isSelected: now == i,
            onPick: () => picked.value = i,
          ),
      ],
    ),
  );

  testWidgets('a plan gift picks its plan, opens and shows the total', (
    t,
  ) async {
    final picked = ValueNotifier(0);
    await pump(t, child: gifts(picked));
    expect(find.byType(Image), findsNothing); // no offer, no gift
    FestiveService.to.apply({'offer': offer});
    await t.pump();
    expect(find.text('+30 days'), findsOneWidget); // readable without a tap
    expect(find.text('+ 50 extra coins'), findsNWidgets(2));
    await t.tap(find.text('+10 days'));
    await t.pump();
    await t.pump(const Duration(seconds: 2));
    expect(picked.value, 1);
    expect(find.text('90 + 10 = 100 days in total'), findsOneWidget);
    await t.tap(find.text('+30 days')); // the other one closes
    await t.pump();
    await t.pump(const Duration(seconds: 2));
    expect(picked.value, 0);
    expect(find.text('365 + 30 = 395 days in total'), findsOneWidget);
    expect(find.textContaining('100 days'), findsNothing);
    await t.tap(find.text('+30 days'));
    await t.pump();
    expect(find.textContaining('in total'), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('plan cards follow what the server sends', (t) async {
    Widget card(String type, double price) => FestivePlanGift(
      typeCode: type,
      price: price,
      days: null,
      isSelected: true,
      onPick: () {},
    );
    await pump(
      t,
      child: Column(
        children: [
          card('SUBT001', 1999),
          card('SUBT003', 199), // coins only
          card('SUBT008', 5000), // refundable deposit: nothing
          card('SUBT003', 20), // under the minimum payment: nothing
        ],
      ),
    );
    FestiveService.to.apply({'offer': offer});
    await t.pump();
    expect(find.text('+30 days'), findsOneWidget);
    expect(find.text('+ 50 extra coins'), findsNWidgets(2));
    // an admin changes the numbers and which plans get days
    FestiveService.to.apply({
      'offer': {
        ...offer,
        'payment_coins': 75,
        'payment_min_amount': 500,
        'plan_bonus_days': [
          {'price': 1999, 'days': 7},
          {'price': 199, 'days': 3},
        ],
        'plan_bonus_types': ['SUBT001', 'SUBT003'],
      },
    });
    await t.pump();
    expect(find.text('+7 days'), findsOneWidget);
    expect(find.text('+3 days'), findsOneWidget);
    expect(find.text('+ 75 extra coins'), findsOneWidget);
    expect(find.textContaining('50 extra'), findsNothing);
    expect(t.takeException(), isNull);
  });

  for (final l in ['en', 'hi', 'te', 'ta', 'kn', 'ml']) {
    testWidgets('an open plan gift fits a narrow phone in $l', (t) async {
      t.view.physicalSize = const Size(320, 640);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      FestiveService.to.apply({'offer': offer});
      await pump(t, lang: l, child: gifts(ValueNotifier(0)));
      expect(t.takeException(), isNull);
      await t.tap(find.byType(FestivePlanGift).first);
      await t.pump();
      await t.pump(const Duration(seconds: 2));
      expect(find.textContaining('395'), findsOneWidget);
      expect(t.takeException(), isNull);
    });
  }

  test('extra days follow the plan price, for time plans only', () {
    FestiveService.to.apply({'offer': offer});
    expect(plan('SUBT001', 1999).festiveDays, 30);
    expect(plan('SUBT001', 399).festiveDays, 0);
    expect(plan('SUBT003', 999).festiveDays, 0);
    // combos have their own prices
    expect(FestiveService.bonusDays('COMBO', 2499), 45);
    expect(FestiveService.bonusDays('COMBO', 1999), 0);
    FestiveService.to.apply(null);
    expect(plan('SUBT001', 1999).festiveDays, 0);
  });

  test('every bundled picture is really shipped', () {
    for (final k in ['christmas', 'new_year']) {
      FestiveService.to.apply({'theme': theme(k)});
      final t = FestiveService.to.theme.value!;
      for (final f in t.pictures) {
        expect(File(f).existsSync(), isTrue, reason: f);
      }
    }
  });
}

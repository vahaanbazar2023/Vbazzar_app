// A user with no auction plan taps a locked Auction Zone module: a full screen with every auction plan, what each opens, the add-ons
// to tick with their prices, and the total.
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:vahaan_mobile_2_0/core/localisation/app_localizations.dart';
import 'package:vahaan_mobile_2_0/features/subscription/models/plan_addon.dart';
import 'package:vahaan_mobile_2_0/features/subscription/models/subscription_plan.dart';
import 'package:vahaan_mobile_2_0/features/subscription/views/auction_plans_screen.dart';
import 'package:vahaan_mobile_2_0/theme/theme_config.dart';

SubscriptionPlan _plan(
  String code,
  String name,
  double price,
  int order,
  List<Map<String, dynamic>> addons,
) => SubscriptionPlan.fromJson({
  'type_code': 'SUBT001',
  'plan_code': code,
  'name': name,
  'price': price,
  'display_order': order,
  'status': 'active',
  'feat_description': '',
  'plan_metric': 'days',
  'plan_metric_value': '30',
  'addons': addons,
});

Map<String, dynamic> _a(String code, String mode, [num price = 0]) => {
  'addon_code': code,
  'name': code,
  'mode': mode,
  'price': price,
};

// Bronze: nothing extra. Silver: both sold as add-ons. Gold: approved included, salvage sold.
final bronze = _plan('PLAN003', 'Bronze', 999, 1, []);
final silver = _plan('PLAN002', 'Silver', 1499, 2, [
  _a(PlanAddonCode.approvedVehicles, 'addon', 399),
  _a(PlanAddonCode.salvageAuction, 'addon', 299),
]);
final gold = _plan('PLAN001', 'Gold', 1999, 3, [
  _a(PlanAddonCode.approvedVehicles, 'included'),
  _a(PlanAddonCode.salvageAuction, 'addon', 199),
]);
final plans = [bronze, silver, gold];

// Refundable deposit (SUBT008): live bidding only.
final deposit = SubscriptionPlan.fromJson({
  'type_code': 'SUBT008',
  'plan_code': 'PLAN_DEP1',
  'name': 'Refundable deposit',
  'price': 10000,
  'display_order': 1,
  'status': 'active',
  'feat_description': '',
  'plan_metric': 'limit',
  'plan_metric_value': '10000000',
});

Widget _app(Widget sheet) => ScreenUtilInit(
  designSize: const Size(375, 812),
  builder: (_, _) => GetMaterialApp(
    theme: ThemeConfig.lightTheme,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: sheet,
  ),
);

Future<void> _tall(WidgetTester tester) async {
  tester.view.physicalSize = const Size(375, 1400) * 2;
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
}

String _payText(WidgetTester tester) {
  final texts = tester
      .widgetList<Text>(
        find.descendant(
          of: find.byKey(const Key('auctionPlansPay')),
          matching: find.byType(Text),
        ),
      )
      .map((t) => t.data ?? '');
  return texts.join(' ');
}

void main() {
  test(
    'plans that open the tapped module come first; admin order otherwise',
    () {
      expect(orderPlansFor(plans, null).map((p) => p.planCode), [
        'PLAN003',
        'PLAN002',
        'PLAN001',
      ]);
      expect(
        orderPlansFor(
          plans,
          PlanAddonCode.salvageAuction,
        ).map((p) => p.planCode),
        ['PLAN002', 'PLAN001', 'PLAN003'],
      );
      expect(planOffers(bronze, PlanAddonCode.approvedVehicles), isFalse);
      expect(planOffers(gold, PlanAddonCode.approvedVehicles), isTrue);
    },
  );

  test('total is the plan plus the ticked add-ons it sells', () {
    expect(planTotal(silver, {}), 1499);
    expect(
      planTotal(silver, {
        PlanAddonCode.approvedVehicles,
        PlanAddonCode.salvageAuction,
      }),
      1499 + 399 + 299,
    );
    // Included add-ons cost nothing extra
    expect(planTotal(gold, {PlanAddonCode.approvedVehicles}), 1999);
  });

  testWidgets(
    'live bidding: every plan, what each opens, add-ons ticked by default, no browse-only option',
    (tester) async {
      await _tall(tester);
      await tester.pumpWidget(
        _app(AuctionPlansScreen(plans: plans, deposits: [deposit])),
      );
      await tester.pumpAndSettle();

      for (final p in plans) {
        expect(find.byKey(Key('auctionPlan_${p.planCode}')), findsOneWidget);
      }
      // Bronze offers neither add-on; Silver sells both; Gold includes approved and sells salvage
      expect(
        find.byKey(const Key('addonNotOnPlan_PLAN003_approved_vehicles')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('addonNotOnPlan_PLAN003_salvage_auction')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('auctionPlanAddon_PLAN002_approved_vehicles')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('auctionPlanAddon_PLAN002_salvage_auction')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('auctionPlanAddon_PLAN001_approved_vehicles')),
        findsNothing,
      );
      expect(
        find.byKey(const Key('auctionPlanAddon_PLAN001_salvage_auction')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('auctionPlansBrowse')), findsNothing);
      // The refundable deposit is highlighted on top and picked by default: live bidding only
      expect(find.byKey(const Key('auctionDeposit_PLAN_DEP1')), findsOneWidget);
      expect(
        tester.getTopLeft(find.byKey(const Key('auctionDeposit_PLAN_DEP1'))).dy,
        lessThan(
          tester.getTopLeft(find.byKey(const Key('auctionPlan_PLAN003'))).dy,
        ),
      );
      expect(
        find.byKey(const Key('addonNotOnPlan_PLAN_DEP1_approved_vehicles')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('addonNotOnPlan_PLAN_DEP1_salvage_auction')),
        findsOneWidget,
      );
      expect(_payText(tester), contains('Refundable deposit'));
      expect(_payText(tester), contains('₹10,000'));
      // One tick badge, on the picked card (the deposit)
      expect(find.byKey(const Key('auctionPickedBadge')), findsOneWidget);
      expect(
        find.descendant(
          of: find
              .ancestor(
                of: find.byKey(const Key('auctionDeposit_PLAN_DEP1')),
                matching: find.byType(Stack),
              )
              .first,
          matching: find.byKey(const Key('auctionPickedBadge')),
        ),
        findsOneWidget,
      );
      // Pick a plan instead: Bronze sells no add-ons, plain price
      await tester.tap(find.byKey(const Key('auctionPlan_PLAN003')));
      await tester.pump();
      // The badge moves to Bronze: still one
      expect(find.byKey(const Key('auctionPickedBadge')), findsOneWidget);
      expect(
        find.descendant(
          of: find
              .ancestor(
                of: find.byKey(const Key('auctionPlan_PLAN003')),
                matching: find.byType(Stack),
              )
              .first,
          matching: find.byKey(const Key('auctionPickedBadge')),
        ),
        findsOneWidget,
      );
      expect(_payText(tester), contains('Bronze'));
      expect(_payText(tester), contains('₹999'));
    },
  );

  testWidgets(
    'salvage tapped: plans with salvage first, salvage ticked, both add-ons can be added',
    (tester) async {
      await _tall(tester);
      await tester.pumpWidget(
        _app(
          AuctionPlansScreen(
            plans: plans,
            deposits: [deposit],
            focus: PlanAddonCode.salvageAuction,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('auctionPlansBrowse')), findsNothing);
      // The deposit is listed after the plans
      expect(find.byKey(const Key('auctionDeposit_PLAN_DEP1')), findsOneWidget);
      // Silver first; everything it sells comes ticked: plan + approved + salvage
      expect(_payText(tester), contains('Silver'));
      expect(_payText(tester), contains('₹2,197'));
      // Untick approved: plan + salvage
      await tester.tap(
        find.byKey(const Key('auctionPlanAddon_PLAN002_approved_vehicles')),
      );
      await tester.pump();
      expect(_payText(tester), contains('₹1,798'));
      // Untick salvage too: just the plan
      await tester.tap(
        find.byKey(const Key('auctionPlanAddon_PLAN002_salvage_auction')),
      );
      await tester.pump();
      expect(_payText(tester), contains('₹1,499'));
      // Pick Gold: approved included, salvage ticked
      await tester.tap(find.byKey(const Key('auctionPlan_PLAN001')));
      await tester.pump();
      expect(_payText(tester), contains('Gold'));
      expect(_payText(tester), contains('₹2,198'));
    },
  );

  testWidgets(
    'three plans and the deposit fit on a phone screen without scrolling',
    (tester) async {
      for (final size in const [Size(390, 844), Size(375, 812)]) {
        tester.view.physicalSize = size * 3;
        tester.view.devicePixelRatio = 3;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          _app(AuctionPlansScreen(plans: plans, deposits: [deposit])),
        );
        await tester.pumpAndSettle();
        final scroll = tester.state<ScrollableState>(
          find
              .descendant(
                of: find.byType(SingleChildScrollView),
                matching: find.byType(Scrollable),
              )
              .first,
        );
        expect(scroll.position.maxScrollExtent, 0, reason: '$size');
      }
    },
  );

  testWidgets('no plans on sale says so', (tester) async {
    await _tall(tester);
    await tester.pumpWidget(_app(const AuctionPlansScreen(plans: [])));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('auctionPlansPay')), findsNothing);
    expect(find.textContaining('No auction plans'), findsOneWidget);
  });
}

// Every way a user can hold an auction plan when add-ons come up: buying just the add-ons on a plan they already
// have, renewing (add-ons they hold stay ticked), buying a new plan while one runs (it queues, add-ons open today),
// an add-on already open through another plan, a payment still being confirmed, and a plan that offers nothing.
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:vahaan_mobile_2_0/core/localisation/app_localizations.dart';
import 'package:vahaan_mobile_2_0/features/subscription/models/plan_addon.dart';
import 'package:vahaan_mobile_2_0/features/subscription/models/subscription_plan.dart';
import 'package:vahaan_mobile_2_0/features/subscription/services/plan_addon_gate.dart';
import 'package:vahaan_mobile_2_0/features/subscription/views/plan_addon_sheet.dart';
import 'package:vahaan_mobile_2_0/features/subscription/views/plan_addons_panel.dart';
import 'package:vahaan_mobile_2_0/features/subscription/views/plan_addons_screen.dart';
import 'package:vahaan_mobile_2_0/features/subscription/views/running_plan_addon_sheet.dart';
import 'package:vahaan_mobile_2_0/theme/theme_config.dart';

Widget _app(Widget home) => ScreenUtilInit(
  designSize: const Size(375, 812),
  builder: (_, _) => GetMaterialApp(
    theme: ThemeConfig.lightTheme,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: home,
  ),
);

Map<String, dynamic> _addon(String code, String state, {num? price, String? ends}) => {
  'addon_code': code,
  'name': code,
  'state': state,
  'price': price,
  'ends_at': ends,
};

RunningAuctionPlan _running(
  String sub,
  String plan,
  String end,
  List<Map<String, dynamic>> addons,
) => RunningAuctionPlan.fromJson({
  'user_sub_code': sub,
  'plan_code': plan,
  'plan_name': plan == 'PLAN001' ? 'Gold' : 'Silver',
  'end_date': end,
  'addons': addons,
});

Future<void> _phone(WidgetTester tester) async {
  tester.view.physicalSize = const Size(375, 667) * 2; // iPhone SE
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
}

void main() {
  group('model', () {
    final gold = _running('ACC1', 'PLAN001', '2027-03-01T00:00:00', [
      _addon('approved_vehicles', 'active', price: 399, ends: '2027-03-01T00:00:00'),
      _addon('salvage_auction', 'available', price: 399),
    ]);
    final silver = _running('ACC2', 'PLAN002', '2027-01-10T00:00:00', [
      _addon('approved_vehicles', 'covered'),
      _addon('salvage_auction', 'pending', price: 299),
    ]);
    final mine = MyPlanAddons(
      access: const {'approved_vehicles': true, 'salvage_auction': false},
      plans: [silver, gold],
    );

    test('picking a plan you already run sells only its add-ons', () {
      expect(mine.runningCopyWithAddons('PLAN001')?.userSubCode, 'ACC1');
      expect(gold.buyable.map((a) => a.addonCode), ['salvage_auction']);
      // Silver has nothing left to buy (covered + pending): buying Silver again is a real renewal
      expect(mine.runningCopyWithAddons('PLAN002'), isNull);
      expect(mine.runningCopyWithAddons('PLAN003'), isNull);
    });

    test('covered and pending add-ons are not for sale; a new plan queues after the latest running one', () {
      expect(silver.addon('approved_vehicles')!.isCovered, isTrue);
      expect(silver.addon('approved_vehicles')!.canBuy, isFalse);
      expect(silver.addon('salvage_auction')!.canBuy, isFalse);
      expect(mine.isPending('salvage_auction'), isTrue);
      expect(mine.runningUntil, DateTime(2027, 3, 1));
      expect(const MyPlanAddons().runningUntil, isNull);
    });
  });

  group('add-ons only sheet', () {
    testWidgets('shows each add-on state, ticks what was asked for, pays only for the add-ons', (tester) async {
      await _phone(tester);
      RunningPlanAddonChoice? choice;
      final plan = _running('ACC1', 'PLAN001', '2027-03-01T00:00:00', [
        _addon('approved_vehicles', 'available', price: 399),
        _addon('salvage_auction', 'available', price: 299),
      ]);
      await tester.pumpWidget(_app(Scaffold(
        body: Builder(
          builder: (_) => Center(
            child: TextButton(
              onPressed: () async => choice = await showRunningPlanAddonSheet(
                plan,
                preselect: const ['salvage_auction'],
                offerRenew: true,
              ),
              child: const Text('open'),
            ),
          ),
        ),
      )));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.text('You already have Gold'), findsOneWidget);
      expect(find.textContaining('1 Mar 2027'), findsOneWidget);
      expect(find.text('₹299'), findsWidgets); // only salvage ticked
      await tester.tap(find.byKey(const Key('runningAddonOption_approved_vehicles')));
      await tester.pump();
      expect(find.text('Pay ₹698'), findsOneWidget);
      await tester.tap(find.text('Pay ₹698'));
      await tester.pumpAndSettle();
      expect(choice?.renew, isFalse);
      expect(choice?.addons.toSet(), {'approved_vehicles', 'salvage_auction'});
    });

    testWidgets('"Renew instead" goes back to buying the whole plan', (tester) async {
      await _phone(tester);
      RunningPlanAddonChoice? choice;
      final plan = _running('ACC1', 'PLAN001', '2027-03-01T00:00:00', [
        _addon('approved_vehicles', 'included'),
        _addon('salvage_auction', 'available', price: 299),
      ]);
      await tester.pumpWidget(_app(Scaffold(
        body: Builder(
          builder: (_) => TextButton(
            onPressed: () async => choice = await showRunningPlanAddonSheet(plan, offerRenew: true),
            child: const Text('open'),
          ),
        ),
      )));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.text('Included'), findsOneWidget);
      await tester.tap(find.byKey(const Key('runningAddonRenew')));
      await tester.pumpAndSettle();
      expect(choice?.renew, isTrue);
    });

    testWidgets('active, covered and pending add-ons show their state, with nothing to tick', (tester) async {
      await _phone(tester);
      final plan = _running('ACC2', 'PLAN002', '2027-01-10T00:00:00', [
        _addon('approved_vehicles', 'covered'),
        _addon('salvage_auction', 'pending', price: 299),
      ]);
      await tester.pumpWidget(_app(Scaffold(
        body: Builder(
          builder: (_) => TextButton(
            onPressed: () => showRunningPlanAddonSheet(plan),
            child: const Text('open'),
          ),
        ),
      )));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.text('Open through another plan'), findsOneWidget);
      expect(find.text('Payment being confirmed'), findsOneWidget);
      expect(find.byType(Checkbox), findsNothing);
      expect(find.text('Pay ₹0'), findsOneWidget);
    });
  });

  group('buying a plan while another runs', () {
    testWidgets('the plan sheet says it queues and the add-ons open today', (tester) async {
      await _phone(tester);
      final plan = SubscriptionPlan.fromJson({
        'type_code': 'SUBT001',
        'plan_code': 'PLAN001',
        'name': 'Gold',
        'price': 1999,
        'display_order': 0,
        'status': 'active',
        'feat_description': '',
        'plan_metric': 'days',
        'plan_metric_value': '365',
        'addons': [
          {'addon_code': 'salvage_auction', 'name': 'Salvage', 'mode': 'addon', 'price': 399},
        ],
      });
      List<String>? picked;
      await tester.pumpWidget(_app(Scaffold(
        body: Builder(
          builder: (_) => TextButton(
            onPressed: () async => picked = await showPlanAddonSheet(
              plan,
              preselect: const ['salvage_auction'],
              queuedAfter: DateTime(2027, 1, 10),
            ),
            child: const Text('open'),
          ),
        ),
      )));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('addonQueuedNote')), findsOneWidget);
      expect(find.textContaining('10 Jan 2027'), findsOneWidget);
      await tester.tap(find.text('Pay ₹2,398'));
      await tester.pumpAndSettle();
      expect(picked, ['salvage_auction']);
    });
  });

  group('My Plans add-ons panel', () {
    testWidgets('lists the add-on states on the plan and offers "Buy add-ons"', (tester) async {
      await _phone(tester);
      final mine = MyPlanAddons(plans: [
        _running('ACC1', 'PLAN001', '2027-03-01T00:00:00', [
          _addon('approved_vehicles', 'active', price: 399, ends: '2027-03-01T00:00:00'),
          _addon('salvage_auction', 'available', price: 299),
        ]),
      ]);
      await tester.pumpWidget(_app(Scaffold(
        body: PlanAddonsPanel(userSubCode: 'ACC1', load: () async => mine),
      )));
      await tester.pumpAndSettle();
      expect(find.text('Active until 1 Mar 2027'), findsOneWidget);
      expect(find.text('₹299'), findsOneWidget);
      expect(find.byKey(const Key('planAddonsBuy')), findsOneWidget);
    });

    testWidgets('no button when nothing is left to buy; hidden on a plan that offers no add-ons', (tester) async {
      await _phone(tester);
      final mine = MyPlanAddons(plans: [
        _running('ACC1', 'PLAN001', '2027-03-01T00:00:00', [
          _addon('approved_vehicles', 'included'),
          _addon('salvage_auction', 'covered'),
        ]),
        _running('ACC9', 'PLAN014', '2027-03-01T00:00:00', [
          _addon('approved_vehicles', 'not_available'),
          _addon('salvage_auction', 'not_available'),
        ]),
      ]);
      await tester.pumpWidget(_app(Scaffold(
        body: Column(children: [
          PlanAddonsPanel(userSubCode: 'ACC1', load: () async => mine),
          PlanAddonsPanel(userSubCode: 'ACC9', load: () async => mine),
        ]),
      )));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('planAddonsPanel_ACC1')), findsOneWidget);
      expect(find.byKey(const Key('planAddonsBuy')), findsNothing);
      expect(find.byKey(const Key('planAddonsPanel_ACC9')), findsNothing);
    });
  });

  group('add-ons page for a running plan', () {
    Future<PlanAddonsChoice?> open(WidgetTester tester, RunningAuctionPlan plan, {String focus = 'salvage_auction'}) async {
      PlanAddonsChoice? result;
      await tester.pumpWidget(_app(Scaffold(
        body: Builder(
          builder: (_) => TextButton(
            onPressed: () async => result = await showPlanAddons(plan, focus),
            child: const Text('open'),
          ),
        ),
      )));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      return result;
    }

    testWidgets('plan on top with its end date; both add-ons ticked; one payment for both', (tester) async {
      await _phone(tester);
      final plan = _running('ACC1', 'PLAN001', '2027-03-01T00:00:00', [
        _addon('approved_vehicles', 'available', price: 399),
        _addon('salvage_auction', 'available', price: 299),
      ]);
      PlanAddonsChoice? result;
      await tester.pumpWidget(_app(Scaffold(
        body: Builder(
          builder: (_) => TextButton(
            onPressed: () async => result = await showPlanAddons(plan, 'salvage_auction'),
            child: const Text('open'),
          ),
        ),
      )));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      expect(find.text('Gold'), findsOneWidget);
      expect(
        tester.widget<Text>(find.byKey(const Key('planAddonsValidity'))).data,
        startsWith('Valid till 1 Mar 2027'),
      );
      // Each add-on runs with the plan.
      expect(
        tester.widget<Text>(find.byKey(const Key('planAddonStatus_salvage_auction'))).data,
        'Till 1 Mar 2027, with your plan',
      );
      expect(find.byKey(const Key('planAddonPickedBadge')), findsNWidgets(2));
      expect(tester.widget<Text>(find.byKey(const Key('planAddonsTotal'))).data, '₹698');
      // The tapped module is listed first.
      expect(
        tester.getTopLeft(find.byKey(const Key('planAddon_salvage_auction'))).dy,
        lessThan(tester.getTopLeft(find.byKey(const Key('planAddon_approved_vehicles'))).dy),
      );

      // Untick one: the total follows.
      await tester.tap(find.byKey(const Key('planAddon_approved_vehicles')));
      await tester.pump();
      expect(tester.widget<Text>(find.byKey(const Key('planAddonsTotal'))).data, '₹299');
      await tester.tap(find.byKey(const Key('planAddon_approved_vehicles')));
      await tester.pump();

      await tester.tap(find.byKey(const Key('planAddonsPayButton')));
      await tester.pumpAndSettle();
      expect(result, isA<PayPlanAddons>());
      expect((result! as PayPlanAddons).addonCodes, ['salvage_auction', 'approved_vehicles']);
      expect(tester.takeException(), isNull);
    });

    testWidgets('only what can be bought is ticked: included, open, pending or not sold are not', (tester) async {
      await _phone(tester);
      for (final state in ['included', 'active', 'covered', 'pending', 'not_available']) {
        await open(tester, _running('ACC1', 'PLAN001', '2027-03-01T00:00:00', [
          _addon('approved_vehicles', state, price: state == 'pending' ? 399 : null),
          _addon('salvage_auction', 'available', price: 299),
        ]));
        expect(find.byKey(const Key('planAddonPickedBadge')), findsOneWidget, reason: state);
        expect(find.byKey(const Key('planAddonPrice_approved_vehicles')), findsNothing, reason: state);
        expect(tester.widget<Text>(find.byKey(const Key('planAddonsTotal'))).data, '₹299', reason: state);
        Get.back();
        await tester.pumpAndSettle();
      }
    });

    testWidgets('plan does not sell the module: nothing to pay, "See plans" points to other plans', (tester) async {
      await _phone(tester);
      PlanAddonsChoice? result;
      final plan = _running('ACC2', 'PLAN002', '2027-01-10T00:00:00', [
        _addon('approved_vehicles', 'not_available'),
        _addon('salvage_auction', 'not_available'),
      ]);
      await tester.pumpWidget(_app(Scaffold(
        body: Builder(
          builder: (_) => TextButton(
            onPressed: () async => result = await showPlanAddons(plan, 'salvage_auction'),
            child: const Text('open'),
          ),
        ),
      )));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('planAddonPickedBadge')), findsNothing);
      expect(tester.widget<Text>(find.byKey(const Key('planAddonsTotal'))).data, '₹0');
      // Pay does nothing with nothing ticked.
      await tester.tap(find.byKey(const Key('planAddonsPayButton')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('planAddonsPay')), findsOneWidget);
      await tester.tap(find.byKey(const Key('planAddonsSeePlans')));
      await tester.pumpAndSettle();
      expect(result, isA<SeeOtherPlans>());
    });
  });
}

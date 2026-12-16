import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:vahaan_mobile_2_0/core/localisation/app_localizations.dart';
import 'package:vahaan_mobile_2_0/core/network/endpoints/api_endpoints.dart';
import 'package:vahaan_mobile_2_0/core/network/network_service.dart';
import 'package:vahaan_mobile_2_0/features/salvage_auction/models/salvage_models.dart';
import 'package:vahaan_mobile_2_0/features/salvage_auction/services/salvage_api.dart';
import 'package:vahaan_mobile_2_0/features/salvage_auction/views/salvage_auctions_screen.dart';
import 'package:vahaan_mobile_2_0/features/salvage_auction/views/salvage_vehicle_detail_screen.dart';
import 'package:vahaan_mobile_2_0/features/salvage_auction/views/salvage_vehicles_screen.dart';
import 'package:vahaan_mobile_2_0/features/main_shell/controllers/main_shell_controller.dart';
import 'package:vahaan_mobile_2_0/features/payment/models/payment_models.dart';
import 'package:vahaan_mobile_2_0/features/subscription/controllers/subscription_controller.dart';
import 'package:vahaan_mobile_2_0/features/subscription/models/plan_addon.dart';
import 'package:vahaan_mobile_2_0/features/subscription/models/subscription_image.dart';
import 'package:vahaan_mobile_2_0/features/subscription/models/subscription_plan.dart';
import 'package:vahaan_mobile_2_0/features/subscription/models/user_subscription.dart';
import 'package:vahaan_mobile_2_0/features/subscription/services/subscription_service.dart';
import 'package:vahaan_mobile_2_0/features/subscription/views/plan_addon_sheet.dart';
import 'package:vahaan_mobile_2_0/theme/theme_config.dart';

const _vehicleJson = {
  'vehicle_id': 'SVH000000001',
  'auction_id': 'SAU000000001',
  'make': 'Maruti',
  'model': 'Swift',
  'variant': 'VXi',
  'year': 2019,
  'registration_no': 'MH12AB1234',
  'loss_type': 'flood',
  'insurer_name': 'ACME General',
  'accident_date': '2026-11-02',
  'rc_status': 'active',
  'is_drivable': false,
  'salvage_certificate_available': true,
  'minimum_price': 50000.0,
  'images': ['https://example.com/1.jpg'],
  'auction_end_date': '2099-12-16T18:00:00+05:30',
  'auction_phase': 'live',
  'bid_increment_amount': 1000.0,
  'current_highest_bid': 61000.0,
  'bidder_count': 3,
  'minimum_next_bid': 62000.0,
  'your_bid': 60000.0,
  'user_vehicle_bid_count': 2,
  'max_user_vehicles_bid_limit': 10,
  'is_highest_bidder': false,
  'is_wishlisted': true,
  'is_watchlisted': false,
  'is_auto_bid_enabled': false,
};

class _FakeApi extends SalvageApi {
  _FakeApi();
  SalvageVehicle? vehicleResult;
  final bids = <double>[];
  int auctionCalls = 0;

  @override
  Future<({List<SalvageAuction> auctions, SalvagePagination pagination})> auctions({
    String tab = SalvageTab.live,
    String? vehicleType,
    String? insurerName,
    int page = 1,
    int pageSize = 20,
  }) async {
    auctionCalls++;
    if (tab != SalvageTab.live) return (auctions: <SalvageAuction>[], pagination: const SalvagePagination());
    return (
      auctions: [
        SalvageAuction.fromJson({
          'auction_id': 'SAU000000001',
          'auction_title': 'ACME flood salvage - Pune',
          'start_at': '2026-12-15T10:00:00+05:30',
          'end_at': '2099-12-16T18:00:00+05:30',
          'phase': 'live',
          'insurer_name': 'ACME General',
          'city': 'Pune',
          'state': 'Maharashtra',
          'vehicle_count': 12,
        }),
      ],
      pagination: const SalvagePagination(total: 1),
    );
  }

  @override
  Future<SalvageVehicle> vehicle(String vehicleId) async => vehicleResult ?? SalvageVehicle.fromJson(_vehicleJson);

  @override
  Future<SalvageBidResult> placeBid({
    required String auctionId,
    required String vehicleId,
    required double amount,
  }) async {
    bids.add(amount);
    return const SalvageBidResult(message: 'Bid placed', isHighestBidder: true);
  }
}

Widget _app(Widget home) => ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => GetMaterialApp(
        theme: ThemeConfig.lightTheme,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: home,
      ),
    );

SubscriptionPlan _plan(String code, double price, List<Map<String, dynamic>> addons) => SubscriptionPlan.fromJson({
      'type_code': 'SUBT001',
      'plan_code': code,
      'name': code,
      'price': price,
      'display_order': 0,
      'status': 'active',
      'feat_description': '',
      'plan_metric': 'days',
      'plan_metric_value': '30',
      'addons': addons,
    });

class _FakePlans implements SubscriptionService {
  final List<SubscriptionPlan> plans;
  _FakePlans(this.plans);
  @override
  Future<({List<SubscriptionPlan> plans, List<SubscriptionImage> images})> fetchPlans({
    required String userId,
    required String subscriptionSource,
  }) async =>
      (plans: plans, images: <SubscriptionImage>[]);
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));
  tearDown(Get.reset);

  // A call without the token gets 401, which the app treats as an expired session and logs the user out.
  test('salvage and plan add-on endpoints are sent with the Bearer token', () {
    final network = NetworkService();
    for (final path in [
      ApiEndpoints.salvageAuctionListings,
      ApiEndpoints.salvageVehicleListings,
      ApiEndpoints.salvageVehicleDetails,
      ApiEndpoints.salvageBid,
      ApiEndpoints.salvageWishlistToggle,
      ApiEndpoints.salvageWatchlistToggle,
      ApiEndpoints.salvageAutoBidToggle,
      ApiEndpoints.salvageMyBids,
      ApiEndpoints.salvageMyWins,
      ApiEndpoints.salvageBidLimit,
      '${ApiEndpoints.salvageWinningLetter}/42',
      ApiEndpoints.planAddonsMy,
      ApiEndpoints.planAddonsBuy,
    ]) {
      expect(network.requiresAuthenticationForTest(path), isTrue, reason: path);
    }
  });

  group('models', () {
    test('vehicle parses salvage details and the bid state', () {
      final v = SalvageVehicle.fromJson(_vehicleJson);
      expect(v.title, '2019 Maruti Swift VXi');
      expect(v.lossType, 'flood');
      expect(v.isDrivable, isFalse);
      expect(v.accidentDate, DateTime(2026, 11, 2));
      expect(v.minimumNextBid, 62000);
      expect(v.hasBid, isTrue);
      expect(v.isHighestBidder, isFalse);
      expect(v.canBid, isTrue);
      expect(v.images, ['https://example.com/1.jpg']);
    });

    test('no bids left: cannot bid', () {
      final v = SalvageVehicle.fromJson({..._vehicleJson, 'user_vehicle_bid_count': 10});
      expect(v.bidsUsedUp, isTrue);
      expect(v.canBid, isFalse);
    });

    test('rule errors become SalvageApiException with the server code', () {
      expect(
        () => unwrapSalvageResponse({
          'status': 'error',
          'code': 403,
          'message': 'Salvage auctions need the salvage add-on',
          'error': {
            'details': {'code': 'SALVAGE_ACCESS_REQUIRED', 'message': 'x'},
          },
        }),
        throwsA(isA<SalvageApiException>()
            .having((e) => e.code, 'code', 'SALVAGE_ACCESS_REQUIRED')
            .having((e) => e.isAccessRequired, 'access', isTrue)
            .having((e) => e.message, 'message', 'Salvage auctions need the salvage add-on')),
      );
      expect(const SalvageApiException('BID_EXCEEDS_LIMIT', '').needsBidLimit, isTrue);
      expect(unwrapSalvageResponse({'status': 'success', 'data': {'a': 1}}), {'a': 1});
    });

    test('my-subscriptions reads has_salvage_access', () {
      final d = MySubscriptionsData.fromJson({
        'data': {
          'subscriptions': [],
          'additional_details': {'has_salvage_access': true, 'has_approved_vehicle_access': false},
        },
      });
      expect(d.hasSalvageAccess, isTrue);
      expect(d.hasApprovedVehicleAccess, isFalse);
    });
  });

  group('plan add-ons', () {
    test('plan listing carries the add-ons; only paid ones can be picked', () {
      final p = _plan('PLAN002', 999, [
        {'addon_code': 'approved_vehicles', 'name': 'Approved Vehicles', 'mode': 'included', 'price': 0},
        {'addon_code': 'salvage_auction', 'name': 'Salvage Auction', 'mode': 'addon', 'price': 700},
      ]);
      expect(p.addons, hasLength(2));
      expect(p.paidAddons.map((a) => a.addonCode), ['salvage_auction']);
      expect(p.addon('approved_vehicles')!.isIncluded, isTrue);
    });

    test('add-ons go to /payments/initiate', () {
      final req = InitiatePaymentReq(
        userId: 'U1',
        planCode: 'PLAN002',
        forPayment: 1699,
        addons: const ['salvage_auction'],
      );
      expect(req.toJson()['addons'], ['salvage_auction']);
      expect(const InitiatePaymentReq(userId: 'U1', planCode: 'P').toJson().containsKey('addons'), isFalse);
    });

    test('the add-on is bought on the running plan that ends last', () {
      final mine = MyPlanAddons.fromJson({
        'access': {'approved_vehicles': true, 'salvage_auction': false},
        'plans': [
          {
            'user_sub_code': 'US1',
            'plan_code': 'PLAN003',
            'plan_name': 'Bronze',
            'end_date': '2027-01-10T00:00:00',
            'addons': [
              {'addon_code': 'salvage_auction', 'state': 'available', 'price': 500},
            ],
          },
          {
            'user_sub_code': 'US2',
            'plan_code': 'PLAN002',
            'plan_name': 'Silver',
            'end_date': '2027-06-10T00:00:00',
            'addons': [
              {'addon_code': 'salvage_auction', 'state': 'available', 'price': 700},
              {'addon_code': 'approved_vehicles', 'state': 'included'},
            ],
          },
        ],
      });
      expect(mine.hasAccess(PlanAddonCode.approvedVehicles), isTrue);
      expect(mine.hasAccess(PlanAddonCode.salvageAuction), isFalse);
      expect(mine.planToBuyOn(PlanAddonCode.salvageAuction)!.userSubCode, 'US2');
      expect(mine.planToBuyOn(PlanAddonCode.approvedVehicles), isNull);
      expect(mine.isPending(PlanAddonCode.salvageAuction), isFalse);
    });

    test('"See plans" for salvage shows only plans that include or sell it', () async {
      final c = SubscriptionController(
        subscriptionSource: 'SUBT001',
        extraArgs: const {'only_addon': 'salvage_auction'},
        service: _FakePlans([
          _plan('PLAN001', 1999, [
            {'addon_code': 'salvage_auction', 'mode': 'included', 'price': 0},
          ]),
          _plan('PLAN002', 999, [
            {'addon_code': 'salvage_auction', 'mode': 'addon', 'price': 700},
          ]),
          _plan('PLAN099', 399, []),
        ]),
      );
      c.onInit();
      while (c.isLoading.value) {
        await Future<void>.delayed(Duration.zero);
      }
      expect(c.plans.map((p) => p.planCode).toSet(), {'PLAN001', 'PLAN002'});
    });

    testWidgets('add-on sheet: included shown, ticking the add-on adds its price', (tester) async {
      tester.view.physicalSize = const Size(375, 667) * 2; // iPhone SE
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      List<String>? result;
      final plan = _plan('PLAN002', 999, [
        {'addon_code': 'approved_vehicles', 'name': 'Approved Vehicles', 'mode': 'included', 'price': 0},
        {'addon_code': 'salvage_auction', 'name': 'Salvage Auction', 'mode': 'addon', 'price': 700},
      ]);
      await tester.pumpWidget(_app(Scaffold(
        body: Builder(
          builder: (context) => Center(
            child: TextButton(
              onPressed: () async => result = await showPlanAddonSheet(plan),
              child: const Text('open'),
            ),
          ),
        ),
      )));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.text('Included'), findsOneWidget);
      expect(find.text('₹999'), findsWidgets);
      await tester.tap(find.byKey(const Key('addonOption_salvage_auction')));
      await tester.pump();
      expect(find.text('₹1,699'), findsOneWidget);
      await tester.tap(find.text('Pay ₹1,699'));
      await tester.pumpAndSettle();
      expect(result, ['salvage_auction']);
    });
  });

  group('screens', () {
    testWidgets('auctions list shows the live salvage auction card', (tester) async {
      Get.put(MainShellController());
      await tester.pumpWidget(_app(SalvageAuctionsScreen(api: _FakeApi())));
      await tester.pumpAndSettle(const Duration(milliseconds: 100));
      expect(find.text('ACME flood salvage - Pune'), findsOneWidget);
      expect(find.text('12 vehicles'), findsOneWidget);
      expect(find.text('Pune, Maharashtra'), findsOneWidget);
    });

    testWidgets('vehicle card shows loss type and outbid state', (tester) async {
      await tester.pumpWidget(_app(Scaffold(
        body: SalvageVehicleCard(vehicle: SalvageVehicle.fromJson(_vehicleJson), onTap: () {}),
      )));
      await tester.pump();
      expect(find.text('Flood'), findsOneWidget);
      expect(find.text('Outbid'), findsOneWidget);
      expect(find.text('Highest bid ₹61,000'), findsOneWidget);
    });

    testWidgets('bidding sends the amount picked in the dialog', (tester) async {
      tester.view.physicalSize = const Size(393, 852) * 3;
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      Get.put(MainShellController());
      final api = _FakeApi();
      await tester.pumpWidget(_app(SalvageVehicleDetailScreen(
        api: api,
        vehicle: SalvageVehicle.fromJson(_vehicleJson),
      )));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('Place bid · from ₹62,000'), findsOneWidget);
      expect(find.text('Bids used 2/10'), findsOneWidget);
      await tester.tap(find.text('Place bid · from ₹62,000'));
      await tester.pumpAndSettle(const Duration(milliseconds: 100));
      await tester.tap(find.byIcon(Icons.add_rounded));
      await tester.pump();
      await tester.tap(find.byKey(const Key('salvageBidConfirm')));
      await tester.pump(const Duration(milliseconds: 300));
      expect(api.bids, [63000]);
      await tester.pump(const Duration(seconds: 4));
    });

    testWidgets('a bid below the minimum is refused in the dialog', (tester) async {
      await tester.pumpWidget(_app(Scaffold(body: SalvageBidDialog(vehicle: SalvageVehicle.fromJson(_vehicleJson)))));
      await tester.enterText(find.byKey(const Key('salvageBidAmount')), '1000');
      await tester.tap(find.byKey(const Key('salvageBidConfirm')));
      await tester.pump();
      expect(find.text('Bid at least ₹62,000'), findsOneWidget);
    });
  });
}

import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart' as dio;
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:vahaan_mobile_2_0/core/storage/local_storage_service.dart';
import 'package:vahaan_mobile_2_0/core/storage/storage_keys.dart';
import 'package:vahaan_mobile_2_0/core/localisation/app_localizations.dart';
import 'package:vahaan_mobile_2_0/core/network/endpoints/api_endpoints.dart';
import 'package:vahaan_mobile_2_0/core/network/network_service.dart';
import 'package:vahaan_mobile_2_0/features/auction/controllers/auction_category_controller.dart';
import 'package:vahaan_mobile_2_0/features/auction/views/auction_category_screen.dart';
import 'package:vahaan_mobile_2_0/features/auction/services/auction_push.dart';
import 'package:vahaan_mobile_2_0/routes/app_routes.dart';
import 'package:vahaan_mobile_2_0/features/salvage_auction/models/salvage_models.dart';
import 'package:vahaan_mobile_2_0/features/salvage_auction/services/salvage_api.dart';
import 'package:vahaan_mobile_2_0/features/salvage_auction/services/salvage_feed.dart';
import 'package:vahaan_mobile_2_0/features/salvage_auction/views/salvage_my_bids_screen.dart';
import 'package:vahaan_mobile_2_0/features/salvage_auction/views/salvage_saved_screen.dart';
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
  'loss_type': 'total_loss',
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
  Map<String, dynamic> json = {..._vehicleJson};
  final bids = <double>[];

  /// Category, loss type, state, city and insurer of the last list call.
  List<String?> filters = const [];
  final vehicleCalls = <({String? tab, String? search, bool watchlisted})>[];
  final autoBid = <bool>[];
  Object? bidError;
  Object? listError;
  List<SalvageMyBid> myBidItems = const [];

  @override
  Future<SalvageVehiclePage> vehicles({
    String? auctionId,
    String? tab,
    String? search,
    String? vehicleType,
    String? lossType,
    String? state,
    String? city,
    String? insurerName,
    bool wishlistedOnly = false,
    bool watchlistedOnly = false,
    int page = 1,
    int pageSize = 20,
  }) async {
    filters = [vehicleType, lossType, state, city, insurerName];
    vehicleCalls.add((tab: tab, search: search, watchlisted: watchlistedOnly));
    if (listError != null) throw listError!;
    return SalvageVehiclePage.fromJson({
      'vehicles': tab == SalvageTab.closingToday
          ? <Map<String, dynamic>>[]
          : [
              {
                ...json,
                if (tab == SalvageTab.upcoming) 'auction_phase': 'upcoming',
              },
            ],
      'pagination': {'total': 1, 'page': 1},
      'available_bid_limit': 250000.0,
    });
  }

  @override
  Future<SalvageVehicle> vehicle(String vehicleId) async =>
      SalvageVehicle.fromJson(json);

  @override
  Future<SalvageMyBidPage> myBids({
    bool wins = false,
    String? search,
    int page = 1,
    int pageSize = 20,
  }) async => SalvageMyBidPage(bids: myBidItems);

  @override
  Future<bool> toggleWishlist(String vehicleId) async =>
      json['is_wishlisted'] = json['is_wishlisted'] != true;

  @override
  Future<({bool watchlisted, bool autoBid})> toggleWatchlist(
    String vehicleId,
  ) async {
    final on = json['is_watchlisted'] != true;
    json['is_watchlisted'] = on;
    return (watchlisted: on, autoBid: false);
  }

  @override
  Future<({bool enabled, SalvageBidResult result})> setAutoBid(
    String vehicleId,
    bool enabled,
  ) async {
    autoBid.add(enabled);
    json['is_auto_bid_enabled'] = enabled;
    return (enabled: enabled, result: const SalvageBidResult());
  }

  @override
  Future<SalvageBidResult> placeBid({
    required String auctionId,
    required String vehicleId,
    required double amount,
  }) async {
    bids.add(amount);
    if (bidError != null) throw bidError!;
    json = {
      ...json,
      'your_bid': amount,
      'current_highest_bid': amount,
      'minimum_next_bid': amount + 1000,
      'is_highest_bidder': true,
    };
    return const SalvageBidResult(message: 'Bid placed', isHighestBidder: true);
  }
}

/// Answers by path; the paths asked are kept with their parameters.
class _FakeNet extends GetxService implements NetworkService {
  final asked = <String, Map<String, dynamic>?>{};

  dio.Response<T> _answer<T>(String path) => dio.Response<T>(
    requestOptions: dio.RequestOptions(path: path),
    data:
        switch (path) {
              ApiEndpoints.salvageCategoryCounts => {
                'data': {
                  'categories': [
                    {
                      'category': '4w',
                      'count': 2,
                      'bid_increment_amount': 1000,
                    },
                    {'category': 'cv', 'count': 0},
                    {'category': 'other', 'category_name': 'Other', 'count': 1},
                  ],
                },
              },
              ApiEndpoints.states => {
                'data': {
                  'states': [
                    {'state_id': '27', 'state_name': 'Maharashtra'},
                  ],
                },
              },
              ApiEndpoints.cities => {
                'data': {
                  'cities': [
                    {'city_id': '1', 'city_name': 'Pune'},
                  ],
                },
              },
              ApiEndpoints.salvageInsurers => {
                'data': [
                  {'insurer_name': 'ACME General'},
                ],
              },
              _ => <String, dynamic>{},
            }
            as T,
  );

  @override
  dynamic noSuchMethod(Invocation i) {
    final path = i.positionalArguments.first as String;
    asked[path] = i.namedArguments[#queryParameters] as Map<String, dynamic>?;
    return Future.value(_answer<dynamic>(path));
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

SubscriptionPlan _plan(
  String code,
  double price,
  List<Map<String, dynamic>> addons,
) => SubscriptionPlan.fromJson({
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
  Future<({List<SubscriptionPlan> plans, List<SubscriptionImage> images})>
  fetchPlans({
    required String userId,
    required String subscriptionSource,
  }) async => (plans: plans, images: <SubscriptionImage>[]);
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  setUpAll(() async {
    // The first-visit tours of the shared auction screens read local storage.
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (_) async => Directory.systemTemp.createTempSync('salvage').path,
        );
    await LocalStorageService.initialize();
    for (final id in ['auction_listing', 'auction_category']) {
      LocalStorageService.to.setBool(StorageKeys.screenTourSeen(id), true);
    }
  });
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
      expect(v.lossType, 'total_loss');
      expect(v.isDrivable, isFalse);
      expect(v.accidentDate, DateTime(2026, 11, 2));
      expect(v.minimumNextBid, 62000);
      expect(v.hasBid, isTrue);
      expect(v.isHighestBidder, isFalse);
      expect(v.canBid, isTrue);
      expect(v.images, ['https://example.com/1.jpg']);
    });

    test('no bids left: cannot bid', () {
      final v = SalvageVehicle.fromJson({
        ..._vehicleJson,
        'user_vehicle_bid_count': 10,
      });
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
        throwsA(
          isA<SalvageApiException>()
              .having((e) => e.code, 'code', 'SALVAGE_ACCESS_REQUIRED')
              .having((e) => e.isAccessRequired, 'access', isTrue)
              .having(
                (e) => e.message,
                'message',
                'Salvage auctions need the salvage add-on',
              ),
        ),
      );
      expect(
        const SalvageApiException('BID_EXCEEDS_LIMIT', '').needsBidLimit,
        isTrue,
      );
      expect(
        unwrapSalvageResponse({
          'status': 'success',
          'data': {'a': 1},
        }),
        {'a': 1},
      );
    });

    test('my-subscriptions reads has_salvage_access', () {
      final d = MySubscriptionsData.fromJson({
        'data': {
          'subscriptions': [],
          'additional_details': {
            'has_salvage_access': true,
            'has_approved_vehicle_access': false,
          },
        },
      });
      expect(d.hasSalvageAccess, isTrue);
      expect(d.hasApprovedVehicleAccess, isFalse);
    });
  });

  group('plan add-ons', () {
    test('plan listing carries the add-ons; only paid ones can be picked', () {
      final p = _plan('PLAN002', 999, [
        {
          'addon_code': 'approved_vehicles',
          'name': 'Approved Vehicles',
          'mode': 'included',
          'price': 0,
        },
        {
          'addon_code': 'salvage_auction',
          'name': 'Salvage Auction',
          'mode': 'addon',
          'price': 700,
        },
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
      expect(
        const InitiatePaymentReq(
          userId: 'U1',
          planCode: 'P',
        ).toJson().containsKey('addons'),
        isFalse,
      );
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
              {
                'addon_code': 'salvage_auction',
                'state': 'available',
                'price': 500,
              },
            ],
          },
          {
            'user_sub_code': 'US2',
            'plan_code': 'PLAN002',
            'plan_name': 'Silver',
            'end_date': '2027-06-10T00:00:00',
            'addons': [
              {
                'addon_code': 'salvage_auction',
                'state': 'available',
                'price': 700,
              },
              {'addon_code': 'approved_vehicles', 'state': 'included'},
            ],
          },
        ],
      });
      expect(mine.hasAccess(PlanAddonCode.approvedVehicles), isTrue);
      expect(mine.hasAccess(PlanAddonCode.salvageAuction), isFalse);
      expect(
        mine.planToBuyOn(PlanAddonCode.salvageAuction)!.userSubCode,
        'US2',
      );
      expect(mine.planToBuyOn(PlanAddonCode.approvedVehicles), isNull);
      expect(mine.isPending(PlanAddonCode.salvageAuction), isFalse);
    });

    test(
      '"See plans" for salvage shows only plans that include or sell it',
      () async {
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
      },
    );

    testWidgets(
      'add-on sheet: included shown, ticking the add-on adds its price',
      (tester) async {
        tester.view.physicalSize = const Size(375, 667) * 2; // iPhone SE
        tester.view.devicePixelRatio = 2;
        addTearDown(tester.view.reset);
        List<String>? result;
        final plan = _plan('PLAN002', 999, [
          {
            'addon_code': 'approved_vehicles',
            'name': 'Approved Vehicles',
            'mode': 'included',
            'price': 0,
          },
          {
            'addon_code': 'salvage_auction',
            'name': 'Salvage Auction',
            'mode': 'addon',
            'price': 700,
          },
        ]);
        await tester.pumpWidget(
          _app(
            Scaffold(
              body: Builder(
                builder: (context) => Center(
                  child: TextButton(
                    onPressed: () async =>
                        result = await showPlanAddonSheet(plan),
                    child: const Text('open'),
                  ),
                ),
              ),
            ),
          ),
        );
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
      },
    );
  });

  test('salvage pushes open the salvage screens', () {
    String? to(String action) =>
        AuctionPush.routeFor({'module': 'salvage_auction', 'action': action});
    expect(to('auto_bid_placed'), AppRoutes.salvageWatchlist);
    expect(to('outbid'), AppRoutes.salvageMyBids);
    expect(to('something_else'), isNull);
  });

  group('SalvageFeed', () {
    SalvageFeed<String> feed(
      Future<List<String>> Function(int) read, {
      bool dropMissing = false,
      bool next = false,
    }) => SalvageFeed<String>(
      idOf: (e) => e[0],
      dropMissing: dropMissing,
      fetch: (p) async => (
        items: await read(p),
        pagination: SalvagePagination(hasNext: next && p == 1),
      ),
    );

    testWidgets('fresh figures swap in without moving anything', (
      tester,
    ) async {
      var data = ['a1', 'b1'];
      final f = feed((_) async => data);
      await f.load();
      data = ['b2', 'a2', 'c1'];
      await f.refreshInPlace();
      expect(f.items, ['a2', 'b2']);
      f.dispose();
    });

    testWidgets('my bids / watchlist drop what is gone', (tester) async {
      var data = ['a1', 'b1'];
      final f = feed((_) async => data, dropMissing: true);
      await f.load();
      data = ['c1', 'b2'];
      SalvageFeed.notifyChanged();
      await tester.pump();
      expect(f.items, ['c1', 'b2']);
      f.dispose();
    });

    testWidgets('a failed next page keeps the list', (tester) async {
      final f = feed(
        (p) async => p == 1 ? ['a1'] : throw Exception('offline'),
        next: true,
      );
      await f.load();
      await f.loadMore();
      expect(f.items, ['a1']);
      expect(f.error, isNull);
      expect(f.loadingMore, isFalse);
      f.dispose();
    });

    testWidgets('a slow old search never overwrites the new one', (
      tester,
    ) async {
      final answers = [Completer<List<String>>(), Completer<List<String>>()];
      var n = 0;
      final f = feed((_) => answers[n++].future);
      final first = f.load();
      final second = f.load();
      answers[1].complete(['new']);
      await second;
      answers[0].complete(['old']);
      await first;
      expect(f.items, ['new']);
      f.dispose();
    });
  });

  group('screens', () {
    late _FakeApi api;
    Future<void> show(WidgetTester tester, Widget screen) async {
      tester.view.physicalSize = const Size(375, 1400) * 2;
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      Get.put(MainShellController());
      await tester.pumpWidget(_app(screen));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 100));
    }

    Future<void> settle(WidgetTester tester) async {
      for (var i = 0; i < 4; i++) {
        await tester.pump(const Duration(milliseconds: 200));
      }
    }

    Future<void> close(WidgetTester tester) async {
      // Let a snackbar finish first: it animates on the app's overlay.
      for (var i = 0; i < 8; i++) {
        await tester.pump(const Duration(seconds: 1));
      }
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
    }

    setUp(() => api = _FakeApi());

    testWidgets('vehicle list opens on Live with bidding on the card', (
      tester,
    ) async {
      await show(tester, SalvageVehiclesScreen(api: api));
      expect(api.vehicleCalls.map((c) => c.tab), ['live']);
      expect(find.text('Maruti Swift'), findsOneWidget);
      expect(find.text('ACME General'), findsOneWidget);
      expect(find.text('You Are Losing'), findsOneWidget);
      expect(
        find.text('62,000'),
        findsOneWidget,
      ); // the bid box starts at the minimum next bid
      await tester.tap(find.text('See More'));
      await tester.pump();
      expect(find.text('Total loss'), findsOneWidget);
      expect(find.text('₹ 250,000'), findsOneWidget);
      expect(find.text('Bidders'), findsOneWidget);
      await close(tester);
    });

    testWidgets('all categories first, then the vehicles of the one tapped', (
      tester,
    ) async {
      Get.put<NetworkService>(_FakeNet());
      Get.put(
        AuctionCategoryController(salvage: true),
        tag: AuctionCategoryScreen.salvageTag,
      );
      tester.view.physicalSize = const Size(375, 1400) * 2;
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      Get.put(MainShellController());
      await tester.pumpWidget(
        ScreenUtilInit(
          designSize: const Size(375, 812),
          builder: (_, __) => GetMaterialApp(
            // The test font is far wider than the app's.
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: const TextScaler.linear(0.6)),
              child: child!,
            ),
            theme: ThemeConfig.lightTheme,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            initialRoute: AppRoutes.salvageAuctions,
            getPages: [
              GetPage(
                name: AppRoutes.salvageAuctions,
                page: () => const AuctionCategoryScreen(
                  tag: AuctionCategoryScreen.salvageTag,
                ),
              ),
              GetPage(
                name: AppRoutes.salvageVehicles,
                page: () => SalvageVehiclesScreen(api: api),
              ),
            ],
          ),
        ),
      );
      await settle(tester);
      expect(
        find.text('Other'),
        findsOneWidget,
      ); // auctions of mixed vehicles stay reachable
      expect(find.text('Coming Soon'), findsOneWidget);
      await tester.tap(find.text('Four Wheeler'));
      await settle(tester);
      expect(api.filters.first, '4w');
      expect(
        find.text('Four Wheeler'),
        findsOneWidget,
      ); // the list is titled after the category
      expect(find.text('Maruti Swift'), findsOneWidget);
      await close(tester);
    });

    testWidgets('filter sheet: loss type, state, city and insurer', (
      tester,
    ) async {
      final net = _FakeNet();
      Get.put<NetworkService>(net);
      await show(tester, SalvageVehiclesScreen(api: api, vehicleType: '4w'));
      expect(net.asked[ApiEndpoints.salvageInsurers], {
        'tab': 'live',
        'vehicle_type': '4w',
      });
      await tester.tap(
        find.byWidgetPredicate(
          (w) =>
              w is Image &&
              w.image is AssetImage &&
              (w.image as AssetImage).assetName.contains('filter'),
        ),
      );
      await settle(tester);
      for (final (hint, pick) in [
        ('All loss types', 'Partial loss'),
        ('All States', 'Maharashtra'),
        ('All Cities', 'Pune'),
        ('All insurers', 'ACME General'),
      ]) {
        await tester.tap(find.text(hint));
        await settle(tester);
        await tester.tap(find.text(pick).last);
        await settle(tester);
      }
      await tester.tap(find.text('Apply'));
      await settle(tester);
      expect(api.filters, [
        '4w',
        'partial_loss',
        'Maharashtra',
        'Pune',
        'ACME General',
      ]);
      await close(tester);
    });

    testWidgets('placing a bid from the card: confirm, send, then winning', (
      tester,
    ) async {
      await show(tester, SalvageVehiclesScreen(api: api));
      await tester.tap(find.byIcon(Icons.add_circle_outline_rounded));
      await tester.pump();
      await tester.tap(find.text('PLACE BID'));
      await settle(tester);
      expect(api.bids, isEmpty); // nothing is sent before the confirmation
      await tester.tap(find.text('CONFIRM'));
      await settle(tester);
      expect(api.bids, [63000]);
      expect(find.text('You Are Winning'), findsOneWidget);
      expect(find.text('64,000'), findsOneWidget);
      await close(tester);
    });

    testWidgets(
      'a bid below the minimum is refused without asking the server',
      (tester) async {
        await show(tester, SalvageVehiclesScreen(api: api));
        await tester.enterText(
          find.widgetWithText(TextField, '62,000'),
          '1000',
        );
        await tester.tap(find.text('PLACE BID'));
        await settle(tester);
        expect(find.text('Bid at least ₹62,000'), findsOneWidget);
        expect(api.bids, isEmpty);
        await close(tester);
      },
    );

    testWidgets('no bid limit left offers a bid limit plan', (tester) async {
      api.bidError = const SalvageApiException(
        'BID_EXCEEDS_LIMIT',
        'Over your limit',
      );
      await show(tester, SalvageVehiclesScreen(api: api));
      await tester.tap(find.text('PLACE BID'));
      await settle(tester);
      await tester.tap(find.text('CONFIRM'));
      await settle(tester);
      expect(find.text('Over your limit'), findsOneWidget);
      expect(find.text('Increase bid limit'), findsOneWidget);
      await close(tester);
    });

    testWidgets('someone else bidding shows up by itself', (tester) async {
      await show(tester, SalvageVehiclesScreen(api: api));
      api.json = {
        ...api.json,
        'current_highest_bid': 70000.0,
        'minimum_next_bid': 71000.0,
      };
      await tester.pump(SalvageFeed.pollInterval);
      await tester.pump();
      expect(find.text('71,000'), findsOneWidget);
      await close(tester);
    });

    testWidgets('upcoming and closing today tabs', (tester) async {
      await show(tester, SalvageVehiclesScreen(api: api));
      await tester.tap(find.text('Upcoming'));
      await settle(tester);
      expect(find.text('Maruti Swift'), findsOneWidget);
      expect(find.text('PLACE BID'), findsNothing);
      await tester.tap(find.text('Closing Today'));
      await settle(tester);
      expect(find.text('No vehicles found.'), findsOneWidget);
      await close(tester);
    });

    testWidgets('all bids used: no bid box', (tester) async {
      api.json = {...api.json, 'user_vehicle_bid_count': 10};
      await show(tester, SalvageVehiclesScreen(api: api));
      expect(find.text('No bids left on this vehicle'), findsOneWidget);
      expect(find.text('PLACE BID'), findsNothing);
      await close(tester);
    });

    testWidgets('without the add-on the list is locked', (tester) async {
      api.listError = const SalvageApiException('SALVAGE_ACCESS_REQUIRED', 'x');
      await show(tester, SalvageVehiclesScreen(api: api));
      expect(find.byIcon(Icons.lock_rounded), findsOneWidget);
      await close(tester);
    });

    testWidgets('detail: sheet refuses a low amount, then bids', (
      tester,
    ) async {
      await show(
        tester,
        SalvageVehicleDetailScreen(
          api: api,
          vehicle: SalvageVehicle.fromJson(_vehicleJson),
        ),
      );
      expect(find.text('Maruti | Swift'), findsOneWidget);
      expect(find.text('Total loss'), findsOneWidget);
      await tester.tap(find.text('Bid Now'));
      await settle(tester);
      final box = find.descendant(
        of: find.byType(BottomSheet),
        matching: find.byType(TextField),
      );
      await tester.enterText(box, '1000');
      await tester.tap(
        find
            .descendant(
              of: find.byType(BottomSheet),
              matching: find.text('Place Bid'),
            )
            .last,
      );
      await tester.pump();
      expect(find.text('Bid at least ₹62,000'), findsOneWidget);
      await tester.enterText(box, '65000');
      await tester.tap(
        find
            .descendant(
              of: find.byType(BottomSheet),
              matching: find.text('Place Bid'),
            )
            .last,
      );
      await settle(tester);
      await tester.tap(find.text('CONFIRM'));
      await settle(tester);
      expect(api.bids, [65000]);
      expect(find.byType(BottomSheet), findsNothing);
      await close(tester);
    });

    testWidgets(
      'watchlist: auto-bid asks first, removing takes the card away',
      (tester) async {
        api.json = {...api.json, 'is_watchlisted': true};
        await show(tester, SalvageSavedScreen.watchlist(api: api));
        expect(api.vehicleCalls.single.watchlisted, isTrue);
        await tester.tap(find.byType(Switch));
        await settle(tester);
        expect(api.autoBid, isEmpty);
        await tester.tap(find.text('Switch on'));
        await settle(tester);
        expect(api.autoBid, [true]);
        await tester.tap(find.text('Watching'));
        await settle(tester);
        expect(find.text('Maruti Swift'), findsNothing);
        await close(tester);
      },
    );

    SalvageMyBid bid(
      int id,
      String status, {
      String payment = 'pending',
      String phase = 'live',
      bool highest = false,
    }) => SalvageMyBid.fromJson({
      'bid_id': id,
      'auction_id': 'SAU1',
      'vehicle_id': 'SVH$id',
      'bidding_amount': 60000.0,
      'user_vehicle_bid_count': 2,
      'bid_status': status,
      'payment_status': payment,
      'vehicle_details': {
        ..._vehicleJson,
        'vehicle_id': 'SVH$id',
        'auction_phase': phase,
        'is_highest_bidder': highest,
      },
    });

    testWidgets(
      'my bids: open bids can be raised, decided ones show their result',
      (tester) async {
        api.myBidItems = [
          bid(1, 'in_progress'),
          bid(2, 'approved', phase: 'closed'),
        ];
        await show(tester, SalvageMyBidsScreen(api: api));
        expect(find.text('Outbid'), findsOneWidget);
        expect(find.text('Losing'), findsOneWidget);
        expect(find.text('PLACE BID'), findsOneWidget);
        expect(find.text('Won · payment pending'), findsOneWidget);
        expect(find.text('Winning letter'), findsOneWidget);
        await close(tester);
      },
    );

    testWidgets('my wins: payment and winning letter', (tester) async {
      api.myBidItems = [bid(1, 'approved', payment: 'done', phase: 'closed')];
      await show(tester, SalvageMyWinsScreen(api: api));
      expect(find.text('Maruti Swift - MH12AB1234'), findsOneWidget);
      expect(find.text('Paid'), findsOneWidget);
      expect(find.text('Winning letter'), findsOneWidget);
      await close(tester);
    });
  });
}

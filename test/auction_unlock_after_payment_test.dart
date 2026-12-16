// A user with no auction plan opens the Auction Zone (all three modules locked), taps a module, picks a plan on the
// plans screen and pays. Once the payment succeeds the modules it bought open straight away and the user goes in.
//
// Everything runs for real except the two things a test can't reach: the server (a fake that answers the same
// endpoints the app calls, and flips to "plan active" once paid) and the PayU sheet (swapped through
// `auctionCheckout`, which records what would have been charged).
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:vahaan_mobile_2_0/core/localisation/app_localizations.dart';
import 'package:vahaan_mobile_2_0/core/network/endpoints/api_endpoints.dart';
import 'package:vahaan_mobile_2_0/core/network/network_service.dart';
import 'package:vahaan_mobile_2_0/core/storage/local_storage_service.dart';
import 'package:vahaan_mobile_2_0/core/storage/storage_keys.dart';
import 'package:vahaan_mobile_2_0/features/auction/views/auction_type_screen.dart';
import 'package:vahaan_mobile_2_0/features/main_shell/controllers/main_shell_controller.dart';
import 'package:vahaan_mobile_2_0/features/subscription/models/subscription_plan.dart';
import 'package:vahaan_mobile_2_0/features/subscription/services/subscription_guard_service.dart';
import 'package:vahaan_mobile_2_0/features/subscription/views/auction_plans_screen.dart';
import 'package:vahaan_mobile_2_0/routes/app_routes.dart';
import 'package:vahaan_mobile_2_0/theme/theme_config.dart';

Map<String, dynamic> _a(String code, String mode, [num price = 0]) => {
  'addon_code': code,
  'name': code,
  'mode': mode,
  'price': price,
};

Map<String, dynamic> _plan(
  String code,
  String name,
  num price,
  int order,
  List<Map<String, dynamic>> addons,
) => {
  'type_code': 'SUBT001',
  'plan_code': code,
  'name': name,
  'price': price,
  'display_order': order,
  'status': 'active',
  'feat_description': '',
  'plan_metric': 'days',
  'plan_metric_value': '180',
  'addons': addons,
};

final _plans = [
  _plan('PLAN001', 'Gold', 1999, 1, [
    _a('approved_vehicles', 'addon', 399),
    _a('salvage_auction', 'addon', 399),
  ]),
  _plan('PLAN002', 'Silver', 1499, 2, [
    _a('approved_vehicles', 'addon', 299),
    _a('salvage_auction', 'addon', 299),
  ]),
];
final _deposit = {
  'type_code': 'SUBT008',
  'plan_code': 'PLAN_DEP1',
  'name': 'Auction Deposit',
  'price': 10000,
  'display_order': 1,
  'status': 'active',
  'feat_description': '',
  'plan_metric': 'limit',
  'plan_metric_value': '10000000',
};

/// The server: no plan until [activate] (what /payments/success does on the real one).
class _Server implements HttpClientAdapter {
  String? typeCode; // SUBT001 or SUBT008 once paid
  Set<String> addons = {};
  final calls = <String>[];

  void activate(String type, Iterable<String> paidAddons) {
    typeCode = type;
    addons = paidAddons.toSet();
  }

  Map<String, dynamic> _body(String path, dynamic data) {
    if (path.endsWith(ApiEndpoints.mySubscriptions)) {
      final now = DateTime.now();
      return {
        'status': 'success',
        'data': {
          'subscriptions': [
            if (typeCode != null)
              {
                'type_code': typeCode,
                'plan_name': typeCode == 'SUBT008' ? 'Auction Deposit' : 'Gold',
                'plan_code': typeCode == 'SUBT008' ? 'PLAN_DEP1' : 'PLAN001',
                'status': 'active',
                'start_date': now
                    .subtract(const Duration(minutes: 1))
                    .toIso8601String(),
                'end_date': now
                    .add(const Duration(days: 365))
                    .toIso8601String(),
                'user_sub_code': 'US1',
              },
          ],
          'additional_details': {
            'has_approved_vehicle_access': addons.contains('approved_vehicles'),
            'has_salvage_access': addons.contains('salvage_auction'),
          },
        },
      };
    }
    if (path.endsWith(ApiEndpoints.subscriptionListing)) {
      final source = (data is Map ? data['subscription_source'] : null);
      return {
        'status': 'success',
        'data': {
          'plans': source == 'SUBT008' ? [_deposit] : _plans,
          'images': [],
        },
      };
    }
    if (path.endsWith(ApiEndpoints.planAddonsMy)) {
      return {
        'status': 'success',
        'data': {
          'access': {
            'approved_vehicles': addons.contains('approved_vehicles'),
            'salvage_auction': addons.contains('salvage_auction'),
          },
          'plans': [],
        },
      };
    }
    return {'status': 'success', 'data': {}};
  }

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    calls.add(options.path);
    dynamic data = options.data;
    if (data is String) data = jsonDecode(data);
    return ResponseBody.fromString(
      jsonEncode(_body(options.path, data)),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

Widget _page(String name) => Scaffold(body: Center(child: Text(name)));

Widget _app() => ScreenUtilInit(
  designSize: const Size(375, 812),
  builder: (_, _) => GetMaterialApp(
    theme: ThemeConfig.lightTheme,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: const AuctionTypeScreen(),
    getPages: [
      GetPage(name: AppRoutes.auctionCategory, page: () => _page('LIVE OPEN')),
      GetPage(
        name: AppRoutes.salvageAuctions,
        page: () => _page('SALVAGE OPEN'),
      ),
      GetPage(
        name: AppRoutes.approvedVehicleCategory,
        page: () => _page('APPROVED OPEN'),
      ),
    ],
  ),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late _Server server;
  // What PayU was asked to charge.
  SubscriptionPlan? charged;
  List<String>? chargedAddons;

  setUpAll(() async {
    final dir = await Directory.systemTemp.createTemp('auction_unlock_test');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (call) async => dir.path,
        );
    await LocalStorageService.initialize();
    LocalStorageService.to.setBool('tour_seen_auction_type', true);
  });

  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({
      StorageKeys.userId: 'U1',
      StorageKeys.accessToken: 'test-token-0123456789abcdef',
    });
    server = _Server();
    NetworkService.to.dioInstance.httpClientAdapter = server;
    await SubscriptionGuardService.to
        .invalidateAndReload(); // start from "no plan"
    charged = null;
    chargedAddons = null;
    // PayU succeeds and the server records it.
    auctionCheckout = (plan, addons) async {
      charged = plan;
      chargedAddons = addons;
      server.activate(plan.typeCode, addons);
      return true;
    };
  });

  tearDown(() {
    Get.delete<MainShellController>(force: true);
  });

  Future<void> open(WidgetTester tester) async {
    tester.view.physicalSize = const Size(393, 852) * 3;
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    Get.put(MainShellController());
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();
  }

  Future<void> settle(WidgetTester tester) async {
    // Let the snackbar run its course so no timers are left.
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 500));
    }
  }

  testWidgets(
    'Live Bidding: pay the deposit, live bidding opens; the other two stay locked',
    (tester) async {
      await open(tester);
      for (final k in ['live', 'approved', 'salvage']) {
        expect(find.byKey(Key('${k}LockOverlay')), findsOneWidget, reason: k);
      }

      await tester.tap(find.text('Live Bidding').first);
      await tester.pumpAndSettle();
      // The plans screen, with the deposit picked
      expect(find.byKey(const Key('auctionPlansTitle')), findsOneWidget);
      await tester.tap(find.byKey(const Key('auctionPlansPayButton')));
      await tester.pumpAndSettle();

      expect(charged?.planCode, 'PLAN_DEP1');
      expect(chargedAddons, isEmpty);
      // Paid: straight into live bidding
      expect(find.text('LIVE OPEN'), findsOneWidget);
      await settle(tester);

      // Back in the Auction Zone: live is open, approved and salvage still locked
      Get.back();
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('liveLockOverlay')), findsNothing);
      expect(find.byKey(const Key('approvedLockOverlay')), findsOneWidget);
      expect(find.byKey(const Key('salvageLockOverlay')), findsOneWidget);
      await settle(tester);
    },
  );

  testWidgets(
    'Salvage: pay a plan with both add-ons ticked, every module opens and salvage opens at once',
    (tester) async {
      await open(tester);
      await tester.tap(find.text('Insurance Salvage Auction').first);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('auctionPlansTitle')), findsOneWidget);
      // Gold is picked with both add-ons ticked: ₹1,999 + ₹399 + ₹399
      await tester.tap(find.byKey(const Key('auctionPlansPayButton')));
      await tester.pumpAndSettle();

      expect(charged?.planCode, 'PLAN001');
      expect(
        chargedAddons,
        unorderedEquals(['approved_vehicles', 'salvage_auction']),
      );
      expect(planTotal(charged!, chargedAddons!.toSet()), 2797);
      expect(find.text('SALVAGE OPEN'), findsOneWidget);
      await settle(tester);

      Get.back();
      await tester.pumpAndSettle();
      for (final k in ['live', 'approved', 'salvage']) {
        expect(find.byKey(Key('${k}LockOverlay')), findsNothing, reason: k);
      }
      await settle(tester);
    },
  );

  testWidgets(
    'Payment cancelled or failed: nothing opens, the modules stay locked',
    (tester) async {
      auctionCheckout = (plan, addons) async => false;
      await open(tester);
      await tester.tap(find.text('Live Bidding').first);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('auctionPlansPayButton')));
      await tester.pumpAndSettle();

      expect(find.text('LIVE OPEN'), findsNothing);
      expect(find.byKey(const Key('liveLockOverlay')), findsOneWidget);
      await settle(tester);
    },
  );
}

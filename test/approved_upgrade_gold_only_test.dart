import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:vahaan_mobile_2_0/core/localisation/app_localizations.dart';
import 'package:vahaan_mobile_2_0/features/approved_vehicles/services/approved_access_gate.dart';
import 'package:vahaan_mobile_2_0/features/subscription/controllers/subscription_controller.dart';
import 'package:vahaan_mobile_2_0/features/subscription/models/subscription_image.dart';
import 'package:vahaan_mobile_2_0/features/subscription/models/subscription_plan.dart';
import 'package:vahaan_mobile_2_0/features/subscription/services/subscription_service.dart';

/// Approved vehicles open only with Gold (PLAN001). "Upgrade to Gold" used to open the whole Auction Zone
/// screen (every access plan, including ₹399 Monthly, plus the auction deposit), so a user could pay for a plan
/// that doesn't unlock approved vehicles.

SubscriptionPlan _plan(String code, String name, double price) => SubscriptionPlan(
      typeCode: 'SUBT001',
      planCode: code,
      name: name,
      price: price,
      displayOrder: 0,
      status: 'active',
      featDescription: '',
      planMetric: 'days',
      planMetricValue: '30',
    );

class _FakeService implements SubscriptionService {
  final List<SubscriptionPlan> plans;
  _FakeService(this.plans);
  @override
  Future<({List<SubscriptionPlan> plans, List<SubscriptionImage> images})> fetchPlans({
    required String userId,
    required String subscriptionSource,
  }) async =>
      (plans: plans, images: <SubscriptionImage>[]);
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final _all = [
  _plan('PLAN001', 'Gold', 1999),
  _plan('PLAN002', 'Silver', 999),
  _plan('PLAN099', 'Monthly', 399),
];

Future<SubscriptionController> _load(Map<String, dynamic> extraArgs, [List<SubscriptionPlan>? plans]) async {
  final c = SubscriptionController(
    subscriptionSource: 'SUBT001',
    extraArgs: extraArgs,
    service: _FakeService(plans ?? _all),
  );
  c.onInit();
  while (c.isLoading.value) {
    await Future<void>.delayed(Duration.zero);
  }
  return c;
}

void main() {
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  test('only_plan_codes keeps just those plans', () async {
    final c = await _load({'only_plan_codes': ['PLAN001']});
    expect(c.plans.map((p) => p.planCode), ['PLAN001']);
  });

  test('without the filter every plan shows (other screens unchanged)', () async {
    final c = await _load({});
    expect(c.plans.map((p) => p.planCode), ['PLAN001', 'PLAN002', 'PLAN099']);
  });

  test('if Gold is missing from the list, show everything rather than nothing', () async {
    final c = await _load({'only_plan_codes': ['PLAN001']}, [_plan('PLAN002', 'Silver', 999)]);
    expect(c.plans.map((p) => p.planCode), ['PLAN002']);
  });

  testWidgets('"Upgrade to Gold" opens the plain plan list limited to Gold', (tester) async {
    Map<String, dynamic>? opened;
    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => GetMaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const Scaffold(body: ApprovedLockedDialog()),
        getPages: [
          GetPage(name: '/', page: () => const Scaffold(body: ApprovedLockedDialog())),
          GetPage(
            name: '/subscription',
            page: () {
              opened = Get.arguments as Map<String, dynamic>;
              return const Scaffold();
            },
          ),
        ],
      ),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Upgrade to Gold'));
    await tester.pumpAndSettle();
    expect(opened, isNotNull);
    expect(opened!['plans_only'], isTrue); // no Auction Zone choice with the deposit
    expect(opened!['only_plan_codes'], ['PLAN001']);
    expect(opened!['subscription_source'], 'SUBT001');
  });
}

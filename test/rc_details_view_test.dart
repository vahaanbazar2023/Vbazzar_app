// RC details in the Vahaan Bazar theme: a red hero card with the vehicle, status tiles that say at a glance what
// is valid or expired, and the RTO data in sections. No blue anywhere.
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:vahaan_mobile_2_0/core/constants/app_colors.dart';
import 'package:vahaan_mobile_2_0/core/localisation/app_localizations.dart';
import 'package:vahaan_mobile_2_0/core/network/network_service.dart';
import 'package:vahaan_mobile_2_0/core/storage/local_storage_service.dart';
import 'package:vahaan_mobile_2_0/core/storage/storage_keys.dart';
import 'package:vahaan_mobile_2_0/features/main_shell/controllers/main_shell_controller.dart';
import 'package:vahaan_mobile_2_0/features/vehicle_reports/models/vehicle_report_models.dart';
import 'package:vahaan_mobile_2_0/features/vehicle_reports/views/my_vehicle_reports_view.dart';
import 'package:vahaan_mobile_2_0/features/vehicle_reports/views/vehicle_report_view.dart';
import 'package:vahaan_mobile_2_0/theme/theme_config.dart';

final _rc = {
  'registration_number': 'MH12AB1234',
  'owner_name': 'R KUMAR',
  'maker': 'TATA MOTORS',
  'model': 'PRIMA 5530.S',
  'vehicle_class': 'Goods Carrier',
  'body_type': 'Tipper',
  'fuel_type': 'DIESEL',
  'color': 'WHITE',
  'manufactured_month_year': '03/2019',
  'rc_status': 'ACTIVE',
  'insurance_upto': '17-09-2099',
  'fitness_upto': '01-01-2020',
  'blacklist_status': '',
  'chassis_number': 'MAT123456789',
};

class _Server implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(
    RequestOptions o,
    Stream<Uint8List>? s,
    Future<void>? c,
  ) async {
    if (o.path.contains('my-purchases')) {
      return ResponseBody.fromString(
        jsonEncode({
          'status': 'success',
          'data': [
            {
              'purchase_id': 'P1',
              'vehicle_number': 'MH12AB1234',
              'report_type': 'rc',
              'amount': 49,
              'paid_at': '2026-12-16T10:00:00Z',
              'access_until': '2027-01-15T10:00:00Z',
              'active': true,
            },
          ],
        }),
        200,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      );
    }
    return ResponseBody.fromString(
      jsonEncode({
        'status': 'success',
        'data': {
          'status': 'found',
          'data': _rc,
          'fetched_at': '2026-12-16T10:00:00Z',
        },
      }),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    final dir = await Directory.systemTemp.createTemp('rc_view_test');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (call) async => dir.path,
        );
    await LocalStorageService.initialize();
  });
  setUp(() {
    FlutterSecureStorage.setMockInitialValues({
      StorageKeys.userId: 'U1',
      StorageKeys.accessToken: 'test-token-0123456789abcdef',
    });
    NetworkService.to.dioInstance.httpClientAdapter = _Server();
  });
  tearDown(() => Get.delete<MainShellController>(force: true));

  test('RTO dates in every format the RTO sends', () {
    expect(parseRcDate('17-09-2027'), DateTime(2027, 9, 17));
    expect(parseRcDate('17/09/2027'), DateTime(2027, 9, 17));
    expect(parseRcDate('2027-09-17'), DateTime(2027, 9, 17));
    expect(parseRcDate('17-Sep-2027'), DateTime(2027, 9, 17));
    expect(parseRcDate('soon'), isNull);
  });

  testWidgets('RC details: brand hero, status tiles, sections, no blue', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(393, 1600) * 3;
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    Get.put(MainShellController());
    await tester.pumpWidget(
      ScreenUtilInit(
        designSize: const Size(375, 812),
        builder: (_, _) => GetMaterialApp(
          theme: ThemeConfig.lightTheme,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const VehicleReportView(
            vehicleNumber: 'MH12AB1234',
            types: [VehicleReportType.rc],
            initial: VehicleReportType.rc,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Hero: maker + model, class · body, quick facts
    expect(find.byKey(const Key('rcHero')), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('rcHero')),
        matching: find.text('PRIMA 5530.S'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('rcHero')),
        matching: find.text('TATA MOTORS'),
      ),
      findsOneWidget,
    );
    expect(find.text('Goods Carrier · Tipper'), findsOneWidget);
    expect(find.text('DIESEL'), findsWidgets);

    // Status tiles: RC active (green), insurance valid till 2099, fitness expired (red), blacklist clear
    Text valueOf(String key) => tester
        .widgetList<Text>(
          find.descendant(
            of: find.byKey(Key(key)),
            matching: find.byType(Text),
          ),
        )
        .elementAt(1);
    expect(valueOf('rcStatus_rc').data, 'Active');
    expect(valueOf('rcStatus_rc').style?.color, AppColors.successDark);
    expect(valueOf('rcStatus_insurance_upto').data, '17 Sep 2099');
    expect(
      valueOf('rcStatus_insurance_upto').style?.color,
      AppColors.successDark,
    );
    expect(valueOf('rcStatus_fitness_upto').data, 'Expired');
    expect(valueOf('rcStatus_fitness_upto').style?.color, AppColors.primary);
    expect(valueOf('rcStatus_blacklist').data, 'Clear');

    // Sections still list the RTO data
    expect(find.text('R KUMAR'), findsOneWidget);
    expect(find.text('MAT123456789'), findsOneWidget);

    // No blue left on the screen
    const blues = [Color(0xFF1E40AF), Color(0xFF1E3A8A), AppColors.info];
    for (final box in tester.widgetList<Container>(find.byType(Container))) {
      final d = box.decoration;
      if (d is BoxDecoration) {
        expect(blues.contains(d.color), isFalse);
        expect(d.gradient?.colors.any(blues.contains) ?? false, isFalse);
      }
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('Vehicle RC: check-a-vehicle card on top, no floating button', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(393, 852) * 3;
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    Get.put(MainShellController());
    await tester.pumpWidget(
      ScreenUtilInit(
        designSize: const Size(375, 812),
        builder: (_, _) => GetMaterialApp(
          theme: ThemeConfig.lightTheme,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const MyVehicleReportsView(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(FloatingActionButton), findsNothing);
    final card = find.byKey(const Key('vrCheckVehicleCard'));
    expect(card, findsOneWidget);
    // The card sits above the user's reports.
    expect(
      tester.getTopLeft(card).dy,
      lessThan(tester.getTopLeft(find.text('RC Details').first).dy),
    );

    // A wrong number is caught right under the box, nothing is opened.
    await tester.enterText(find.byKey(const Key('vrCheckVehicleInput')), 'ab');
    await tester.tap(find.byKey(const Key('vrCheckVehicleGo')));
    await tester.pumpAndSettle();
    expect(
      find.text('Enter a valid vehicle number, e.g. MH12AB1234'),
      findsOneWidget,
    );
    expect(find.byType(MyVehicleReportsView), findsOneWidget);

    // Typing again clears the error; input is upper-cased.
    await tester.enterText(
      find.byKey(const Key('vrCheckVehicleInput')),
      'mh12ab1234',
    );
    await tester.pump();
    expect(
      find.text('Enter a valid vehicle number, e.g. MH12AB1234'),
      findsNothing,
    );
    expect(find.text('MH12AB1234'), findsWidgets);
    expect(tester.takeException(), isNull);
  });
}

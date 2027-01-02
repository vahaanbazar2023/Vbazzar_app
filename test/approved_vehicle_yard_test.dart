import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:vahaan_mobile_2_0/core/localisation/app_localizations.dart';
import 'package:vahaan_mobile_2_0/core/storage/local_storage_service.dart';
import 'package:vahaan_mobile_2_0/features/approved_vehicles/controllers/approved_vehicle_controller.dart';
import 'package:vahaan_mobile_2_0/features/approved_vehicles/data/models/approved_vehicle_category_model.dart';
import 'package:vahaan_mobile_2_0/features/approved_vehicles/data/models/approved_vehicle_listing_model.dart';
import 'package:vahaan_mobile_2_0/features/approved_vehicles/domain/repositories/approved_vehicle_repository.dart';
import 'package:vahaan_mobile_2_0/features/approved_vehicles/views/my_bookings_screen.dart';
import 'package:vahaan_mobile_2_0/features/approved_vehicles/views/vehicle_detail_screen.dart';
import 'package:vahaan_mobile_2_0/features/approved_vehicles/views/vehicle_listings_screen.dart';
import 'package:vahaan_mobile_2_0/features/main_shell/controllers/main_shell_controller.dart';

class _NoRepository extends Fake implements ApprovedVehicleRepository {}

/// Serves fixed vehicles instead of calling the server.
class _Controller extends ApprovedVehicleController {
  _Controller(this.items) : super(repository: _NoRepository());
  final List<ApprovedVehicleListingModel> items;

  @override
  Future<void> fetchCategories({bool isRefresh = false}) async {}
  @override
  Future<void> fetchSellStates() async {}
  @override
  Future<void> fetchListings({
    required String categoryType,
    bool isRefresh = false,
  }) async => listings.assignAll(items);
  @override
  Future<void> fetchMyBookings({bool isRefresh = false}) async =>
      myBookings.assignAll(items);
}

const _yard = 'Sri Sai Balaji Parking Yard';
const _address =
    'Survey No. 112, near Outer Ring Road Exit 15, Shamshabad, Ranga Reddy District, Telangana 501218';

final _full = _vehicle({
  'brand': 'Tata',
  'asset_description': 'Signa 2823.K tipper',
  'year_of_manufacturing': 2019,
  'price': 1250000,
  'vehicle_status': 'approved',
  'bank_name': 'HDFC Bank',
  'city_name': 'Hyderabad',
  'state_name': 'Telangana',
  'yard_name': _yard,
  'yard_location': _address,
});
final _bare = _vehicle({
  'id': 8,
  'brand': 'Eicher',
  'year_of_manufacturing': 2020,
  'price': 900000,
  'vehicle_status': 'approved',
  'state_name': 'Andhra Pradesh',
});

Future<void> _open(
  WidgetTester tester,
  Widget screen, {
  Object? arguments,
  Size size = const Size(375, 812),
  Locale locale = const Locale('en'),
}) async {
  tester.view.devicePixelRatio = 2;
  tester.view.physicalSize = size * 2;
  addTearDown(tester.view.reset);
  Get.reset();
  addTearDown(Get.reset);
  Get.put(MainShellController());
  Get.put<ApprovedVehicleController>(_Controller([_full, _bare]));
  await tester.pumpWidget(
    ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => GetMaterialApp(
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const SizedBox(),
      ),
    ),
  );
  Get.to(() => screen, arguments: arguments);
  await tester.pump();
  await tester.pump(const Duration(seconds: 1));
}

ApprovedVehicleListingModel _vehicle(Map<String, dynamic> extra) =>
    ApprovedVehicleListingModel.fromJson({
      'id': 7,
      'approved_vehicle_id': 'AVEH000000007',
      'registration_number': 'TS09AB0001',
      ...extra,
    });

void main() {
  setUpAll(() async {
    // The first-visit tours of these screens read local storage.
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (_) async => Directory.systemTemp.createTempSync('appr_yard').path,
        );
    await LocalStorageService.initialize();
    for (final id in ['approved_listing', 'approved_detail']) {
      LocalStorageService.to.setBool('tour_seen_$id', true);
    }
  });

  test('yard name and location are read and shown with city and state', () {
    final v = _vehicle({
      'city_name': 'Hyderabad',
      'state_name': 'Telangana',
      'yard_name': ' Sri Sai Yard ',
      'yard_location': 'Near ORR, Shamshabad',
    });
    expect(v.yardName, 'Sri Sai Yard');
    expect(v.yardLocation, 'Near ORR, Shamshabad');
    expect(v.placeLine, 'Sri Sai Yard, Hyderabad, Telangana');
  });

  test('missing parts are left out, and older responses still parse', () {
    expect(
      _vehicle({'state_name': 'Telangana', 'yard_name': null}).placeLine,
      'Telangana',
    );
    final bare = _vehicle({});
    expect([bare.yardName, bare.yardLocation, bare.placeLine], ['', '', '']);
  });

  for (final size in const [Size(375, 812), Size(320, 640)]) {
    testWidgets('list card: bank, yard, city and state at $size', (
      tester,
    ) async {
      await _open(
        tester,
        const VehicleListingsScreen(),
        size: size,
        arguments: {
          'category': ApprovedVehicleCategoryModel.fromJson({
            'id': 1,
            'category_code': 'CV',
            'category_name': 'Commercial Vehicle',
          }),
        },
      );
      expect(find.text('HDFC Bank'), findsOneWidget);
      expect(find.text('$_yard, Hyderabad, Telangana'), findsOneWidget);
      await tester.drag(find.byType(ListView).first, const Offset(0, -300));
      await tester.pump();
      expect(find.text('Andhra Pradesh'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  for (final locale in AppLocalizations.supportedLocales) {
    testWidgets('details: yard name and full address in $locale', (
      tester,
    ) async {
      await _open(
        tester,
        const VehicleDetailScreen(),
        arguments: {'listing': _full},
        locale: locale,
      );
      final l10n = lookupAppLocalizations(locale);
      expect(find.text(l10n.apprYardName), findsOneWidget);
      expect(find.text(_yard), findsOneWidget);
      expect(find.text(l10n.apprYardLocation), findsOneWidget);
      expect(find.text(_address), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('details: no yard rows when it was not given', (tester) async {
    await _open(
      tester,
      const VehicleDetailScreen(),
      arguments: {'listing': _bare},
    );
    expect(find.text('Yard Name'), findsNothing);
    expect(find.text('Yard Location'), findsNothing);
  });

  testWidgets('my bookings card shows the yard too', (tester) async {
    await _open(tester, const MyBookingsScreen());
    expect(find.text('$_yard, Hyderabad, Telangana'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

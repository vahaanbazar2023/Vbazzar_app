import 'package:flutter_test/flutter_test.dart';
import 'package:vahaan_mobile_2_0/features/auction/controllers/vehicle_listing_controller.dart';
import 'package:vahaan_mobile_2_0/features/auction/services/vehicle_listing_service.dart';

void main() {
  group('VehicleListingController.parseCities', () {
    test('reads {data: {cities}} and sorts by name', () {
      final out = VehicleListingController.parseCities({
        'data': {
          'cities': [
            {'city_id': 'C2', 'city_name': 'Warangal'},
            {'city_id': 'C1', 'city_name': 'Hyderabad'},
          ],
        },
      });
      expect(out.map((c) => c['city_name']), ['Hyderabad', 'Warangal']);
      expect(out.first['city_id'], 'C1');
    });

    test('accepts {data: [...]} and a bare list, skipping bad rows', () {
      final rows = [
        {'city_id': 'C1', 'city_name': 'Pune'},
        {'city_id': '', 'city_name': 'No id'},
        {'city_id': 'C3'},
        'junk',
      ];
      expect(VehicleListingController.parseCities({'data': rows}).length, 1);
      expect(VehicleListingController.parseCities(rows).single['city_name'], 'Pune');
    });

    test('anything else gives an empty list', () {
      expect(VehicleListingController.parseCities(null), isEmpty);
      expect(VehicleListingController.parseCities({'data': 'x'}), isEmpty);
    });
  });

  group('city_id in the listing request', () {
    Map<String, dynamic> body({String cityId = ''}) =>
        VehicleListingService.buildRequestBody(
          userId: 'U1',
          auctionType: 'live_auctions',
          vehicleType: '4w',
          cityId: cityId,
        );

    test('sent when a city is picked', () {
      expect(body(cityId: ' CITY9 ')['city_id'], 'CITY9');
    });

    test('left out when no city is picked, so the body stays as before', () {
      expect(body().containsKey('city_id'), isFalse);
    });
  });
}

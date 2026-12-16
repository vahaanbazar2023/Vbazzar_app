import 'package:flutter_test/flutter_test.dart';
import 'package:vahaan_mobile_2_0/features/auction/controllers/vehicle_listing_controller.dart';
import 'package:vahaan_mobile_2_0/features/auction/models/vehicle_listing.dart';
import 'package:vahaan_mobile_2_0/features/auction/views/acution_vechile_listing.dart';

VehicleListing _v(String id, {int? high, int yours = 0, int? next}) =>
    VehicleListing.fromJson({
      'id': 1,
      'vehicle_id': id,
      'auction_id': 'AUC1',
      'make': 'Hero',
      'model': 'Splendor',
      'your_bid': yours,
      'current_highest_bid': high,
      'minimum_next_bid': next,
    });

void main() {
  group('mergeLiveVehicles', () {
    test("someone else's bid replaces that vehicle, order kept", () {
      final current = [
        _v('A', high: 10000, yours: 10000, next: 11000),
        _v('B', high: 5000, next: 6000),
      ];
      final fresh = [
        _v('B', high: 5000, next: 6000),
        _v('A', high: 12000, yours: 10000, next: 13000), // outbid
      ];
      final out = VehicleListingController.mergeLiveVehicles(current, fresh)!;
      expect(out.map((v) => v.vehicleId), ['A', 'B']);
      expect(out[0].currentHighestBid, 12000);
      expect(out[0].minimumNextBid, 13000);
      expect(identical(out[1], current[1]), isTrue);
    });

    test('nothing changed → null, so the list is not rebuilt', () {
      final current = [_v('A', high: 1, next: 2)];
      expect(
        VehicleListingController.mergeLiveVehicles(current, [
          _v('A', high: 1, next: 2),
        ]),
        isNull,
      );
    });

    test('vehicles missing from the poll stay where they are', () {
      final current = [_v('A', high: 1), _v('Z', high: 9)];
      final out = VehicleListingController.mergeLiveVehicles(current, [
        _v('A', high: 2),
      ])!;
      expect(out.map((v) => v.vehicleId), ['A', 'Z']);
      expect(out[1].currentHighestBid, 9);
    });
  });

  group('nextBidAfterUpdate', () {
    test('raised to the new minimum after being outbid', () {
      expect(
        nextBidAfterUpdate(current: 11000, newMinimum: 13000, editing: false),
        13000,
      );
    });
    test('a higher amount the user chose is kept', () {
      expect(
        nextBidAfterUpdate(current: 20000, newMinimum: 13000, editing: false),
        20000,
      );
    });
    test('left alone while the user is typing', () {
      expect(
        nextBidAfterUpdate(current: 11000, newMinimum: 13000, editing: true),
        11000,
      );
    });
  });
}

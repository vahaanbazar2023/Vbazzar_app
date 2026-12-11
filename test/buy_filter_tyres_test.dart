import 'package:flutter_test/flutter_test.dart';
import 'package:vahaan_mobile_2_0/features/buy_and_sell/controllers/vehicle_detail_controller.dart';
import 'package:vahaan_mobile_2_0/features/buy_and_sell/data/repositories/buy_sell_repository_impl.dart';
import 'package:vahaan_mobile_2_0/features/buy_and_sell/domain/entities/buy_vehicle_entity.dart';

void main() {
  group('Tyres filter options (Tippers / Trucks)', () {
    test('a master-sourced filter without options needs them loaded', () {
      expect(
        BuyVehicleController.needsMasterOptions({
          'type': 'dropdown',
          'source': 'master',
        }),
        isTrue,
      );
      expect(
        BuyVehicleController.needsMasterOptions({
          'source': 'master',
          'options': [],
        }),
        isTrue,
      );
    });

    test('filters that already carry options are left alone', () {
      expect(
        BuyVehicleController.needsMasterOptions({
          'source': 'master',
          'options': [
            {'label': '6', 'value': 'tyre_6'},
          ],
        }),
        isFalse,
      );
      expect(
        BuyVehicleController.needsMasterOptions({
          'type': 'dropdown',
          'options': [
            {'label': 'Tanker', 'value': 'Tanker'},
          ],
        }),
        isFalse,
      );
    });

    test('parses the /tyres body and orders by tyre count, Other last', () {
      final tyres = BuySellRepositoryImpl.parseTyres({
        'tyres': [
          {'tyre_code': 'tyre_10', 'tyre_display_name': '10'},
          {'tyre_code': 'tyre_tipper_other', 'tyre_display_name': 'Other'},
          {'tyre_code': 'tyre_6', 'tyre_display_name': '6'},
          {'tyre_code': 'tyre_16', 'tyre_display_name': '16'},
        ],
        'total_count': 4,
      });
      expect(tyres.map((t) => t.tireCode), [
        'tyre_6',
        'tyre_10',
        'tyre_16',
        'tyre_tipper_other',
      ]);
      expect(tyres.first.tireLabel, '6');
    });

    test('also reads a body wrapped in data, and survives junk', () {
      expect(
        BuySellRepositoryImpl.parseTyres({
          'status': 'success',
          'data': {
            'tyres': [
              {'tyre_code': 'tyre_12', 'tyre_display_name': '12'},
            ],
          },
        }).single.tireCode,
        'tyre_12',
      );
      expect(BuySellRepositoryImpl.parseTyres(null), isEmpty);
      expect(BuySellRepositoryImpl.parseTyres({'tyres': 'x'}), isEmpty);
    });
  });

  group('No. of tyres on vehicle details', () {
    String? label(String? code, [String? name, String? other]) =>
        BuyVehicleEntity.tyreLabel(code, name, other);

    test('shows the tyre count, not the code', () {
      expect(label('tyre_6', '6'), '6');
      expect(label('tyre_10'), '10'); // no tyres_name from the API
    });

    test('"Other" shows what the seller typed, else "Other"', () {
      expect(label('tyre_tipper_other', 'Other', '18'), '18');
      expect(label('tyre_tipper_other', 'Other'), 'Other');
      expect(label('tyre_tipper_other'), 'Other');
    });

    test('nothing to show when there is no tyre count', () {
      expect(label(null), isNull);
      expect(label('  '), isNull);
    });
  });
}

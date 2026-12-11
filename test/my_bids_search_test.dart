import 'package:flutter_test/flutter_test.dart';
import 'package:vahaan_mobile_2_0/features/auction/controllers/my_bids_wins_controller.dart';
import 'package:vahaan_mobile_2_0/features/auction/models/my_bids_wins_models.dart';

MyBidItem _bid() => MyBidItem.fromJson({
  'bid_id': 1,
  'auction_id': 'AUC1',
  'auction_title': 'Kanakadurga Finance Two Wheelers',
  'vehicle_id': 'VEH000000042',
  'vehicle_details': {
    'vehicle_id': 'VEH000000042',
    'make': 'Bajaj',
    'model': 'Pulsar 125 CC',
    'registration_no': 'AP40BH9874',
  },
});

void main() {
  group('MyBidsController.matchesSearch', () {
    final b = _bid();
    bool m(String q) => MyBidsController.matchesSearch(b, q);

    test('empty search shows every bid', () => expect(m('  '), isTrue));
    test('make, model and "make model", any case', () {
      expect(m('bajaj'), isTrue);
      expect(m('PULSAR'), isTrue);
      expect(m('bajaj pulsar'), isTrue);
    });
    test('registration, vehicle id and auction title, partial', () {
      expect(m('ap40'), isTrue);
      expect(m('000042'), isTrue);
      expect(m('kanakadurga'), isTrue);
    });
    test('no match', () => expect(m('activa'), isFalse));
  });

  group('MyBidsController.requestBody', () {
    test('search is sent trimmed while searching', () {
      expect(MyBidsController.requestBody('U1', 2, ' pulsar ')['search'], 'pulsar');
    });
    test('normal request has no search key', () {
      expect(MyBidsController.requestBody('U1', 1, ''), {
        'user_id': 'U1',
        'page': 1,
        'limit': 20,
      });
    });
  });
}

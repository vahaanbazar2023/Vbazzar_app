import 'package:flutter_test/flutter_test.dart';
import 'package:vahaan_mobile_2_0/features/approved_vehicles/data/models/approved_vehicle_listing_model.dart';

const Object _absent = Object();

Map<String, dynamic> _json({Object? bank = _absent}) => {
  'id': 7,
  'approved_vehicle_id': 'AVEH000000007',
  'category_type': 'CV',
  'registration_number': 'TS09AB0001',
  'brand': 'Tata',
  'year_of_manufacturing': 2019,
  'price': 1850000,
  'vehicle_status': 'approved',
  if (bank != _absent) 'bank_name': bank,
};

void main() {
  test('bank_name from /appr-veh-listings is parsed and shown', () {
    final l = ApprovedVehicleListingModel.fromJson(_json(bank: 'HDFC Bank'));
    expect(l.bankName, 'HDFC Bank');
    expect(l.displayBankName, 'HDFC Bank');
  });

  test('NIL means no bank, so nothing is shown', () {
    final l = ApprovedVehicleListingModel.fromJson(_json(bank: ' nil '));
    expect(l.displayBankName, '');
  });

  test('older responses without bank_name still parse', () {
    expect(ApprovedVehicleListingModel.fromJson(_json()).displayBankName, '');
    expect(ApprovedVehicleListingModel.fromJson(_json(bank: null)).displayBankName, '');
  });
}

// Cancelling on the PayU page must tell the server the payment was not paid. Before, only a real failure was
// reported: a cancel left what the payment started (e.g. an Approved Vehicles add-on) "pending" for 30 minutes,
// and tapping the module showed "Your payment ... is being confirmed" instead of letting the user pay again.
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vahaan_mobile_2_0/core/network/endpoints/api_endpoints.dart';
import 'package:vahaan_mobile_2_0/features/payment/controllers/payment_controller.dart';
import 'package:vahaan_mobile_2_0/features/payment/models/payment_models.dart';
import 'package:vahaan_mobile_2_0/features/payment/services/payment_service.dart';

class _Server implements HttpClientAdapter {
  final calls = <(String path, Map<String, dynamic> body)>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions o,
    Stream<Uint8List>? s,
    Future<void>? c,
  ) async {
    final body = o.data is Map
        ? Map<String, dynamic>.from(o.data as Map)
        : <String, dynamic>{};
    calls.add((o.path, body));
    return ResponseBody.fromString(
      jsonEncode({
        'status': 'success',
        'data': {'transaction_status': 'failed'},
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

PaymentData _started(String txn) => PaymentData.fromJson({
  'payment_id': 'PAY1',
  'txn_id': txn,
  'payu_form_data': {
    'txnid': txn,
    'amount': '999.00',
    'productinfo': 'Approved Vehicles',
    'udf1': 'PAY1',
  },
});

void main() {
  late _Server server;
  late PaymentController pc;

  setUp(() {
    server = _Server();
    final dio = Dio(BaseOptions(baseUrl: 'https://payments.test'))
      ..httpClientAdapter = server;
    pc = PaymentController(service: PaymentService(dio: dio));
  });

  test('a cancelled payment is reported to the server as not paid', () async {
    pc.paymentData.value = _started('TXN42');
    var cancelledShown = false;
    pc.onCancelled = () => cancelledShown = true;

    await pc.onPaymentCancel({'isTxnInitiated': false});

    expect(cancelledShown, isTrue);
    expect(pc.status.value, PaymentStatus.cancelled);
    expect(server.calls, hasLength(1));
    final (path, body) = server.calls.single;
    expect(path, ApiEndpoints.paymentFailure);
    expect(body['txnid'], 'TXN42');
    expect(body['udf1'], 'PAY1');
  });

  test('a PayU SDK error is reported the same way', () async {
    pc.paymentData.value = _started('TXN43');
    await pc.onError({'error': 'Network error'});
    expect(server.calls.single.$1, ApiEndpoints.paymentFailure);
    expect(server.calls.single.$2['txnid'], 'TXN43');
  });

  test('nothing is reported when no payment was started', () async {
    await pc.onPaymentCancel(null);
    expect(server.calls, isEmpty);
    expect(pc.status.value, PaymentStatus.cancelled);
  });
}

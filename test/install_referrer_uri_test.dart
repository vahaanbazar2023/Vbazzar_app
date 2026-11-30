import 'package:flutter_test/flutter_test.dart';
import 'package:vahaan_mobile_2_0/core/services/deep_link_service.dart';

void main() {
  group('DeepLinkService.installReferrerUri', () {
    test('shared vehicle install -> the same /open link', () {
      final uri = DeepLinkService.installReferrerUri('ref=VB0000013&content=vehicle%2FBSVEH000000073');
      expect(uri.toString(), 'https://www.vahaanbazar.com/open/vehicle/BSVEH000000073?ref=VB0000013');
    });

    test('auction vehicle without ref', () {
      final uri = DeepLinkService.installReferrerUri('content=auction-vehicle%2FAV0000001');
      expect(uri.toString(), 'https://www.vahaanbazar.com/open/auction-vehicle/AV0000001');
    });

    test('organic / unrelated installs give nothing', () {
      expect(DeepLinkService.installReferrerUri(null), isNull);
      expect(DeepLinkService.installReferrerUri('utm_source=google-play&utm_medium=organic'), isNull);
      expect(DeepLinkService.installReferrerUri('content=%2F..%2F'), isNull);
    });
  });
}

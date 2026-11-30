import 'package:flutter_test/flutter_test.dart';
import 'package:vahaan_mobile_2_0/core/services/deep_link_service.dart';

/// Deferred deep links: someone taps a vehicle shared from the app, doesn't have the app, installs it from Play
/// and opens it. Play hands the app the install referrer the share link put on the Play Store URL; it becomes
/// the same /open link a tap would have opened (referral code kept for sign-up, the vehicle opens after login).
String? link(String? referrer) => DeepLinkService.installReferrerUri(referrer)?.toString();

void main() {
  test('website /open page format: content=<type>/<id>', () {
    expect(link('ref=VB0000013&content=vehicle%2FBSVEH000000073'),
        'https://www.vahaanbazar.com/open/vehicle/BSVEH000000073?ref=VB0000013');
    expect(link('content=auction-vehicle%2FAV0000001'), 'https://www.vahaanbazar.com/open/auction-vehicle/AV0000001');
    expect(link('ref=VB1&content=approved-vehicle%2FAVEH12'),
        'https://www.vahaanbazar.com/open/approved-vehicle/AVEH12?ref=VB1');
  });

  test('backend store redirect format: content_type + content_id', () {
    expect(link('ref=VB1&content_type=buy_vehicle&content_id=BSVEH1'),
        'https://www.vahaanbazar.com/open/vehicle/BSVEH1?ref=VB1');
    expect(link('content_type=approved_vehicle&content_id=AVEH9'),
        'https://www.vahaanbazar.com/open/approved-vehicle/AVEH9');
  });

  test('a shared referral link keeps the referral code', () {
    expect(link('ref=VB0000160&content=referral'), 'https://www.vahaanbazar.com/open/referral?ref=VB0000160');
    expect(link('ref=VB0000160&content_type=referral'), 'https://www.vahaanbazar.com/open/referral?ref=VB0000160');
  });

  test('other installs and anything odd give nothing', () {
    expect(link(null), isNull);
    expect(link(''), isNull);
    expect(link('utm_source=google-play&utm_medium=organic'), isNull); // organic
    expect(link('ref=VB1'), isNull); // no content
    expect(link('content=vehicle'), isNull); // no id
    expect(link('content=%2F..%2F'), isNull); // path tricks
    expect(link('content=vehicle%2Fa%2Fb'), isNull); // too deep
    expect(link('content=unknown%2FX1'), isNull); // not a shared type
    expect(link('content=vehicle%2FBS%20VEH'), isNull); // unsafe id
  });

  test('an unsafe referral code is dropped, the vehicle still opens', () {
    expect(link('ref=%3Cx%3E&content=vehicle%2FBSVEH1'), 'https://www.vahaanbazar.com/open/vehicle/BSVEH1');
  });
}

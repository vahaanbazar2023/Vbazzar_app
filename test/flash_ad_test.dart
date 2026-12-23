import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vahaan_mobile_2_0/features/flash_ad/flash_ad.dart';

Map<String, dynamic> row(int id, dynamic banner) => {
  'id': id,
  'banner': banner,
  'title': 'Offer $id',
  'free_text': null,
  'redirect_type': 'internal_screen',
  'redirect_value': '/subscription',
};
dynamic body(dynamic banners) => {
  'status': 'success',
  'data': {'banners': banners},
};

void main() {
  test('picks the newest ad that has a picture', () {
    final ad = FlashAd.pick(
      body([
        row(3, ['https://x/3.png']),
        row(7, ['https://x/7.png', 'bad']),
        row(5, ['https://x/5.png']),
        row(9, []),
        'junk',
      ]),
    )!;
    expect((ad.id, ad.text), (7, ''));
    expect(ad.images, ['https://x/7.png']);
  });

  test('nothing to show', () {
    for (final b in [null, 'x', {}, body(null), body([])]) {
      expect(FlashAd.pick(b), isNull);
    }
  });

  Future<List<bool?>> open(WidgetTester t, {int images = 1}) async {
    final result = <bool?>[];
    final ad = FlashAd.pick(
      body([
        row(1, [for (var i = 0; i < images; i++) 'https://x/$i.png']),
      ]),
    )!;
    await t.pumpWidget(
      ScreenUtilInit(
        designSize: const Size(412, 917),
        builder: (_, _) => MaterialApp(
          home: Builder(
            builder: (c) => TextButton(
              onPressed: () async => result.add(await showFlashAd(c, ad)),
              child: const Text('go'),
            ),
          ),
        ),
      ),
    );
    await t.tap(find.text('go'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));
    expect(find.byIcon(Icons.close_rounded), findsOneWidget);
    return result;
  }

  testWidgets('the close button closes it without opening anything', (t) async {
    final result = await open(t);
    await t.tap(find.byIcon(Icons.close_rounded));
    await t.pumpAndSettle();
    expect(result, [null]);
  });

  testWidgets('a tap on the poster opens its target', (t) async {
    final result = await open(t);
    t
        .widget<GestureDetector>(
          find.descendant(
            of: find.byType(PageView),
            matching: find.byWidgetPredicate(
              (w) => w is GestureDetector && w.onTap != null,
            ),
          ),
        )
        .onTap!();
    await t.pumpAndSettle();
    expect(result, [true]);
  });

  testWidgets('closes by itself after 5 seconds a picture', (t) async {
    final result = await open(t, images: 2);
    await t.pump(const Duration(seconds: 5));
    await t.pumpAndSettle();
    expect(result, isEmpty); // on the second picture now
    await t.pump(const Duration(seconds: 6));
    await t.pumpAndSettle();
    expect(result, [null]);
    expect(t.takeException(), isNull);
  });
}

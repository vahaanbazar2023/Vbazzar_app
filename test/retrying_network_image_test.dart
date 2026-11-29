import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vahaan_mobile_2_0/core/design_system/loaders/app_shimmer.dart';
import 'package:vahaan_mobile_2_0/core/design_system/molecules/retrying_network_image.dart';

/// Home ad banner: a failed download used to leave the banner empty until a pull-to-refresh.
/// Now it shows a shimmer and downloads again by itself.

// 1x1 transparent PNG.
final _png = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=');

class _Server {
  int failuresLeft;
  int requests = 0;
  _Server(this.failuresLeft);
}

// Flutter keeps one HttpClient for all network images, so every test talks to this one server.
final _server = _Server(0);

class _Overrides extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) => _Client(_server);
}

class _Client implements HttpClient {
  final _Server server;
  _Client(this.server);
  @override
  bool autoUncompress = true;
  @override
  Future<HttpClientRequest> getUrl(Uri url) async {
    server.requests++;
    final fail = server.failuresLeft > 0;
    if (fail) server.failuresLeft--;
    return _Request(fail);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Request implements HttpClientRequest {
  final bool fail;
  _Request(this.fail);
  @override
  Future<HttpClientResponse> close() async => _Response(fail);
  @override
  HttpHeaders get headers => _Headers();
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Headers implements HttpHeaders {
  @override
  void add(String name, Object value, {bool preserveHeaderCase = false}) {}
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Response extends Stream<List<int>> implements HttpClientResponse {
  final bool fail;
  _Response(this.fail);
  @override
  int get statusCode => fail ? 503 : 200;
  @override
  int get contentLength => fail ? 0 : _png.length;
  @override
  HttpClientResponseCompressionState get compressionState => HttpClientResponseCompressionState.notCompressed;
  @override
  StreamSubscription<List<int>> listen(void Function(List<int>)? onData,
          {Function? onError, void Function()? onDone, bool? cancelOnError}) =>
      Stream<List<int>>.fromIterable(fail ? const [] : [_png])
          .listen(onData, onError: onError, onDone: onDone, cancelOnError: cancelOnError);
  @override
  Future<E> drain<E>([E? futureValue]) async => futureValue as E;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Widget _app(Widget child) => ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => MaterialApp(home: Scaffold(body: SizedBox(height: 160, width: 343, child: child))),
    );

Future<void> _settle(WidgetTester tester, Duration d) async {
  // Image decoding and the retry timers run outside the fake clock.
  for (var i = 0; i < 20; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
    await tester.pump(d ~/ 20);
  }
}

void main() {
  setUpAll(() => HttpOverrides.global = _Overrides());
  setUp(() {
    imageCache.clear();
    imageCache.clearLiveImages();
  });

  testWidgets('a failed download is tried again and the banner shows up', (tester) async {
    final server = _server
      ..failuresLeft = 2 // first two downloads fail
      ..requests = 0;
    {
      await tester.pumpWidget(_app(const RetryingNetworkImage(url: 'https://cdn.example.com/ad.png')));
      await _settle(tester, const Duration(milliseconds: 100));
      expect(find.byType(AppShimmer), findsOneWidget); // not an empty hole while it retries
      await _settle(tester, const Duration(seconds: 4)); // 1 s + 2 s pauses
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
      await tester.pump();
    }
    expect(server.requests, 3);
    expect(find.byType(AppShimmer), findsNothing);
  });

  testWidgets('gives up after the retries and shows the fallback', (tester) async {
    final server = _server
      ..failuresLeft = 99
      ..requests = 0;
    {
      await tester.pumpWidget(_app(const RetryingNetworkImage(
        url: 'https://cdn.example.com/broken.png',
        failed: Text('no ad'),
      )));
      await _settle(tester, const Duration(seconds: 10)); // 1 + 2 + 4 s
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
      await tester.pump();
    }
    expect(server.requests, 4); // first try + 3 retries
    expect(find.text('no ad'), findsOneWidget);
  });
}

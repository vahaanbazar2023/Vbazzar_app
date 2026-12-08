import 'dart:async';
import 'dart:io' show Platform;

import 'package:app_tracking_transparency/app_tracking_transparency.dart';
import 'package:facebook_app_events/facebook_app_events.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import 'logger_service.dart';

/// Meta (Facebook) App Events, for ads install and conversion attribution.
///
/// The native SDK starts itself at launch and logs installs and app opens on
/// its own. This service adds the app's conversion events and, on iOS, the
/// App Tracking Transparency prompt.
///
/// The App ID and Client Token come from untracked local files
/// (`android/meta.properties`, `ios/Flutter/Meta.xcconfig`; see the
/// `.example` files next to them). Without them the build carries the
/// placeholder App ID `0` and every call here is a no-op.
///
/// Every method is fire-and-forget: it never throws and never blocks the
/// caller.
class MetaEventsService {
  MetaEventsService._();
  static final MetaEventsService instance = MetaEventsService._();
  static MetaEventsService get to => instance;

  static const String _currency = 'INR';
  static const String _placeholderAppId = '0';

  final FacebookAppEvents _fb = FacebookAppEvents();
  final LoggerService _log = LoggerService.instance;

  Future<bool>? _enabled;

  /// True once the native SDK reports a real App ID.
  Future<bool> get _isEnabled => _enabled ??= _resolveEnabled();

  Future<bool> _resolveEnabled() async {
    if (kIsWeb) return false;
    try {
      final id = await _fb.getApplicationId();
      final ok = id != null && id.isNotEmpty && id != _placeholderAppId;
      _log.info(ok
          ? 'Meta SDK active'
          : 'Meta SDK not configured (placeholder App ID); events are skipped');
      return ok;
    } catch (e) {
      _log.info('Meta SDK unavailable, events are skipped: $e');
      return false;
    }
  }

  void _run(String what, Future<void> Function() call) {
    unawaited(() async {
      try {
        if (!await _isEnabled) return;
        await call();
        _log.info('Meta event: $what');
      } catch (e) {
        _log.error('Meta event $what failed: $e');
      }
    }());
  }

  /// iOS: asks for App Tracking Transparency once (the system shows it only
  /// while the status is undetermined). The Meta SDK reads the answer itself.
  ///
  /// iOS silently drops the prompt while the app is inactive, which it is
  /// while another system alert (location, notifications) is closing. So this
  /// waits until the app is active again, then a moment longer.
  Future<void> requestTrackingAuthorization() async {
    if (kIsWeb || !Platform.isIOS) return;
    try {
      if (await AppTrackingTransparency.trackingAuthorizationStatus !=
          TrackingStatus.notDetermined) {
        return;
      }
      await _untilResumed();
      await Future<void>.delayed(const Duration(milliseconds: 800));
      await _untilResumed();
      final result =
          await AppTrackingTransparency.requestTrackingAuthorization();
      _log.info('ATT status: $result');
    } catch (e) {
      _log.error('ATT request failed: $e');
    }
  }

  Future<void> _untilResumed() {
    if (WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) {
      return Future<void>.value();
    }
    final resumed = Completer<void>();
    late final AppLifecycleListener listener;
    listener = AppLifecycleListener(
      onResume: () {
        listener.dispose();
        if (!resumed.isCompleted) resumed.complete();
      },
    );
    return resumed.future;
  }

  /// A new account finished OTP sign-up (standard CompleteRegistration).
  void logRegistration({required String method}) => _run(
        'CompleteRegistration',
        () => _fb.logCompletedRegistration(registrationMethod: method),
      );

  /// An existing user signed in (custom event).
  void logLogin({required String method}) => _run(
        'Login',
        () => _fb.logEvent(name: 'Login', parameters: {'method': method}),
      );

  /// The bid API accepted a bid (custom event).
  void logBidPlaced({
    required String vehicleId,
    required String auctionId,
    required int amount,
  }) =>
      _run(
        'PlaceBid',
        () => _fb.logEvent(
          name: 'PlaceBid',
          parameters: {
            FacebookAppEvents.paramNameContentType: 'vehicle',
            FacebookAppEvents.paramNameContentId: vehicleId,
            'auction_id': auctionId,
            FacebookAppEvents.paramNameCurrency: _currency,
          },
          valueToSum: amount.toDouble(),
        ),
      );

  /// A PayU payment succeeded (standard Purchase). [planCode] tells plans,
  /// inspection charges and other paid items apart in Events Manager.
  void logPurchase({
    required double amount,
    required String planCode,
    String? orderId,
  }) =>
      _run(
        'Purchase',
        () => _fb.logPurchase(
          amount: amount,
          currency: _currency,
          parameters: {
            FacebookAppEvents.paramNameContentType: 'plan',
            FacebookAppEvents.paramNameContentId: planCode,
            if (orderId != null && orderId.isNotEmpty)
              FacebookAppEvents.paramNameOrderId: orderId,
          },
        ),
      );
}

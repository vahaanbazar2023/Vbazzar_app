import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:vahaan_mobile_2_0/features/approved_vehicles/services/approved_access_gate.dart';
import 'package:vahaan_mobile_2_0/features/subscription/services/subscription_guard_service.dart';

/// An admin can give a user approved-vehicle access for a period. The app caches the user's plans, so a "no" from
/// the cache is checked with the server once more before approved vehicles are shown as locked.

class _FakeGuard extends GetxService implements SubscriptionGuardService {
  /// What the server says on each load (first load, then each reload).
  final List<bool> serverAnswers;
  int loads = 0;
  bool _current = false;
  _FakeGuard(this.serverAnswers);

  @override
  Future<void> ensureLoaded({bool forceRefresh = false}) async {
    if (loads > 0 && !forceRefresh) return;
    _current = serverAnswers[loads.clamp(0, serverAnswers.length - 1)];
    loads++;
  }

  @override
  Future<void> invalidateAndReload() => ensureLoaded(forceRefresh: true);

  @override
  bool get hasApprovedVehicleAccess => _current;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  tearDown(Get.reset);

  test('access given after the plans were cached is picked up without a restart', () async {
    final guard = Get.put<SubscriptionGuardService>(_FakeGuard([false, true]));
    expect(await hasApprovedVehicleAccess(), isTrue);
    expect((guard as _FakeGuard).loads, 2); // cached "no", then the server said yes
  });

  test('Gold / access already in the cache: no extra call', () async {
    final guard = Get.put<SubscriptionGuardService>(_FakeGuard([true]));
    expect(await hasApprovedVehicleAccess(), isTrue);
    expect((guard as _FakeGuard).loads, 1);
  });

  test('still no access after asking the server again: locked', () async {
    final guard = Get.put<SubscriptionGuardService>(_FakeGuard([false, false]));
    expect(await hasApprovedVehicleAccess(), isFalse);
    expect((guard as _FakeGuard).loads, 2);
  });
}

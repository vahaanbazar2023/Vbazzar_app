import 'package:flutter/foundation.dart';
import 'package:get/get.dart';

import '../../core/network/network_service.dart';
import 'festive_models.dart';

/// The festive theme and offer that are live now. Both are null (the normal look) until the server says otherwise,
/// and whenever it can't be reached the first time.
class FestiveService extends GetxService {
  static FestiveService get to => Get.isRegistered<FestiveService>()
      ? Get.find<FestiveService>()
      : Get.put(FestiveService(), permanent: true);

  final theme = Rxn<FestiveTheme>();
  final offer = Rxn<FestiveOffer>();

  Future<void> load() async {
    try {
      final res = await NetworkService.to.get<dynamic>(
        '/api/v1/site/public/festive',
      );
      final body = res.data;
      if (body is Map && body['status'] == 'success') apply(body['data']);
    } catch (e) {
      debugPrint('Festive settings not loaded: $e'); // keep what we had
    }
  }

  /// Asks the server again before plan cards show, so a change in admin is on them. Never fails, and a slow answer
  /// doesn't hold the plans back: it updates the cards when it arrives.
  Future<void> refreshOffer() =>
      load().timeout(const Duration(seconds: 3), onTimeout: () {});

  void apply(dynamic data) {
    final map = data is Map ? data : const {};
    theme.value = FestiveTheme.fromJson(map['theme']);
    offer.value = FestiveOffer.fromJson(map['offer']);
  }

  /// Extra days the live offer adds to a plan; 0 when there is none.
  static int bonusDays(String typeCode, double price) =>
      Get.isRegistered<FestiveService>()
      ? Get.find<FestiveService>().offer.value?.daysFor(typeCode, price) ?? 0
      : 0;
}

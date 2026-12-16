// Auction plan add-ons: Approved Vehicles and Salvage Auction on an auction access plan (SUBT001).
//
// The admin sets, per SUBT001 plan, whether each one is included, sold as an add-on at a price, or not offered.
// Add-ons are bought with the plan (sent as `addons` to /payments/initiate) or later on a running plan
// (/api/v1/plan-addons/buy, full price); either way they end when the plan ends.

class PlanAddonCode {
  PlanAddonCode._();
  static const approvedVehicles = 'approved_vehicles';
  static const salvageAuction = 'salvage_auction';
}

/// How a plan offers an add-on (from /subscription/subscription-listing, `plans[].addons`).
class PlanAddonOption {
  final String addonCode;
  final String name;

  /// included | addon
  final String mode;
  final double price;

  const PlanAddonOption({
    required this.addonCode,
    required this.name,
    required this.mode,
    this.price = 0,
  });

  factory PlanAddonOption.fromJson(Map<String, dynamic> json) {
    return PlanAddonOption(
      addonCode: '${json['addon_code'] ?? ''}',
      name: '${json['name'] ?? ''}',
      mode: '${json['mode'] ?? ''}',
      price: (json['price'] as num?)?.toDouble() ?? 0,
    );
  }

  bool get isIncluded => mode == 'included';
  bool get isPaid => mode == 'addon' && price > 0;

  static List<PlanAddonOption> listFrom(dynamic raw) {
    if (raw is! List) return const [];
    return raw
        .whereType<Map>()
        .map(
          (e) => PlanAddonOption.fromJson(e.map((k, v) => MapEntry('$k', v))),
        )
        .where((e) => e.addonCode.isNotEmpty)
        .toList();
  }
}

/// One add-on on one of the user's running plans (from /api/v1/plan-addons/my).
class UserPlanAddon {
  final String addonCode;
  final String name;

  /// included | active | available | pending | covered | not_available
  /// (covered = already open through another of the user's plans: nothing to buy here)
  final String state;
  final double? price;
  final DateTime? endsAt;

  const UserPlanAddon({
    required this.addonCode,
    required this.name,
    required this.state,
    this.price,
    this.endsAt,
  });

  factory UserPlanAddon.fromJson(Map<String, dynamic> json) {
    return UserPlanAddon(
      addonCode: '${json['addon_code'] ?? ''}',
      name: '${json['name'] ?? ''}',
      state: '${json['state'] ?? ''}',
      price: (json['price'] as num?)?.toDouble(),
      endsAt: json['ends_at'] == null
          ? null
          : DateTime.tryParse('${json['ends_at']}'),
    );
  }

  bool get isOpen => state == 'included' || state == 'active';
  bool get canBuy => state == 'available' && (price ?? 0) > 0;
  bool get isPending => state == 'pending';
  bool get isCovered => state == 'covered';
}

/// One running auction access plan with its add-ons.
class RunningAuctionPlan {
  final String userSubCode;
  final String planCode;
  final String planName;
  final DateTime? endDate;
  final List<UserPlanAddon> addons;

  const RunningAuctionPlan({
    required this.userSubCode,
    required this.planCode,
    required this.planName,
    this.endDate,
    this.addons = const [],
  });

  factory RunningAuctionPlan.fromJson(Map<String, dynamic> json) {
    final raw = json['addons'];
    return RunningAuctionPlan(
      userSubCode: '${json['user_sub_code'] ?? ''}',
      planCode: '${json['plan_code'] ?? ''}',
      planName: '${json['plan_name'] ?? ''}',
      endDate: json['end_date'] == null
          ? null
          : DateTime.tryParse('${json['end_date']}'),
      addons: raw is List
          ? raw
                .whereType<Map>()
                .map(
                  (e) => UserPlanAddon.fromJson(
                    e.map((k, v) => MapEntry('$k', v)),
                  ),
                )
                .toList()
          : const [],
    );
  }

  UserPlanAddon? addon(String code) {
    for (final a in addons) {
      if (a.addonCode == code) return a;
    }
    return null;
  }

  /// Add-ons that can be bought on this plan now.
  List<UserPlanAddon> get buyable => addons.where((a) => a.canBuy).toList();
}

/// The user's add-on state: which modules are open now, and every running auction access plan.
class MyPlanAddons {
  final Map<String, bool> access;
  final List<RunningAuctionPlan> plans;

  const MyPlanAddons({this.access = const {}, this.plans = const []});

  factory MyPlanAddons.fromJson(Map<String, dynamic> json) {
    final rawAccess = json['access'];
    final rawPlans = json['plans'];
    return MyPlanAddons(
      access: rawAccess is Map
          ? rawAccess.map((k, v) => MapEntry('$k', v == true))
          : const {},
      plans: rawPlans is List
          ? rawPlans
                .whereType<Map>()
                .map(
                  (e) => RunningAuctionPlan.fromJson(
                    e.map((k, v) => MapEntry('$k', v)),
                  ),
                )
                .toList()
          : const [],
    );
  }

  bool hasAccess(String code) => access[code] == true;

  /// The running plan the add-on can be bought on (the one ending last), if any.
  RunningAuctionPlan? planToBuyOn(String code) {
    final options = plans.where((p) => p.addon(code)?.canBuy ?? false).toList()
      ..sort(
        (a, b) => (b.endDate ?? DateTime(9999)).compareTo(
          a.endDate ?? DateTime(9999),
        ),
      );
    return options.isEmpty ? null : options.first;
  }

  bool isPending(String code) =>
      plans.any((p) => p.addon(code)?.isPending ?? false);

  /// The user's running copy of [planCode] that still has add-ons to buy (the one ending last), if any.
  /// Picking that plan again should sell just the add-ons, not the whole plan.
  RunningAuctionPlan? runningCopyWithAddons(String planCode) {
    final copies =
        plans
            .where((p) => p.planCode == planCode && p.buyable.isNotEmpty)
            .toList()
          ..sort(
            (a, b) => (b.endDate ?? DateTime(9999)).compareTo(
              a.endDate ?? DateTime(9999),
            ),
          );
    return copies.isEmpty ? null : copies.first;
  }

  /// When the user's running auction plans end (the latest); a plan bought now is queued after it.
  DateTime? get runningUntil {
    DateTime? latest;
    for (final p in plans) {
      final end = p.endDate;
      if (end != null && (latest == null || end.isAfter(latest))) latest = end;
    }
    return latest;
  }
}

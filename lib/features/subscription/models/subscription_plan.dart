import '../../../core/extensions/context_extensions.dart';
import '../../festive/festive_service.dart';
import 'plan_addon.dart';

class SubscriptionPlan {
  final String typeCode;
  final String planCode;
  final String name;
  final double price;

  /// Price before discount sent by the server (e.g. ₹99 for an owner number
  /// sold at ₹9). Null for plans without one.
  final double? actualPrice;
  final int displayOrder;
  final String status;
  final String featDescription;
  final String planMetric;
  final String planMetricValue;
  final String? offerBonusDays;
  final String? iconUrlMain;
  final String? iconUrlSupport;
  final String? supportLabel;
  final String? iconUrlCalendar;
  final String? iconUrlShield;
  final String? iconUrlBenefit;
  final String? benefitLabel;

  /// Auction access plans (SUBT001): Approved Vehicles / Salvage Auction, each included or sold as an add-on.
  final List<PlanAddonOption> addons;

  const SubscriptionPlan({
    required this.typeCode,
    required this.planCode,
    required this.name,
    required this.price,
    this.actualPrice,
    required this.displayOrder,
    required this.status,
    required this.featDescription,
    required this.planMetric,
    required this.planMetricValue,
    this.offerBonusDays,
    this.iconUrlMain,
    this.iconUrlSupport,
    this.supportLabel,
    this.iconUrlCalendar,
    this.iconUrlShield,
    this.iconUrlBenefit,
    this.benefitLabel,
    this.addons = const [],
  });

  factory SubscriptionPlan.fromJson(Map<String, dynamic> json) {
    return SubscriptionPlan(
      typeCode: json['type_code'] as String? ?? '',
      planCode: json['plan_code'] as String? ?? '',
      name: json['name'] as String? ?? '',
      price: (json['price'] as num?)?.toDouble() ?? 0.0,
      actualPrice: (json['actual_price'] as num?)?.toDouble(),
      displayOrder: json['display_order'] as int? ?? 0,
      status: json['status'] as String? ?? '',
      featDescription: json['feat_description'] as String? ?? '',
      planMetric: json['plan_metric'] as String? ?? 'days',
      planMetricValue: json['plan_metric_value'] as String? ?? '',
      offerBonusDays: json['offer_bonus_days']?.toString(),
      iconUrlMain: json['icon_url_main'] as String?,
      iconUrlSupport: json['icon_url_support'] as String?,
      supportLabel: json['support_label'] as String?,
      iconUrlCalendar: json['icon_url_calendar'] as String?,
      iconUrlShield: json['icon_url_shield'] as String?,
      iconUrlBenefit: json['icon_url_benefit'] as String?,
      benefitLabel: json['benefit_label'] as String?,
      addons: PlanAddonOption.listFrom(json['addons']),
    );
  }

  /// Add-ons the user can pick and pay for with this plan.
  List<PlanAddonOption> get paidAddons =>
      addons.where((a) => a.isPaid).toList();

  PlanAddonOption? addon(String code) {
    for (final a in addons) {
      if (a.addonCode == code) return a;
    }
    return null;
  }

  /// Extra days from the live festive offer; 0 when there is none.
  int get festiveDays => FestiveService.bonusDays(typeCode, price);

  /// e.g. "99 Days", "99 Days +30 days" during a festive offer, or "₹1,00,000 Limit"
  String get metricLabel {
    if (planMetric == 'days') {
      final days = appL10n.profSubDaysMetric(planMetricValue);
      return festiveDays > 0
          ? '$days ${appL10n.festPlusDays('$festiveDays')}'
          : days;
    }
    final amount = int.tryParse(planMetricValue) ?? 0;
    return appL10n.profSubLimitMetric(_formatAmount(amount));
  }

  String _formatAmount(int amount) {
    final s = amount.toString();
    if (s.length <= 3) return s;
    final lastThree = s.substring(s.length - 3);
    final rest = s.substring(0, s.length - 3);
    final result = StringBuffer();
    for (int i = 0; i < rest.length; i++) {
      if (i != 0 && (rest.length - i) % 2 == 0) result.write(',');
      result.write(rest[i]);
    }
    return '${result.toString()},$lastThree';
  }
}

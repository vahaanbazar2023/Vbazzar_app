import 'dart:ui';

DateTime? _day(dynamic v) => DateTime.tryParse('${v ?? ''}');
int _int(dynamic v) => v is num ? v.toInt() : int.tryParse('${v ?? ''}') ?? 0;

/// "#C62828" → [Color]; [fallback] when it isn't one.
Color _color(dynamic v, Color fallback) {
  final hex = '${v ?? ''}'.replaceFirst('#', '');
  final n = hex.length == 6 ? int.tryParse(hex, radix: 16) : null;
  return n == null ? fallback : Color(0xFF000000 | n);
}

/// The festival look an admin has switched on (Admin Panel → Festive Themes).
class FestiveTheme {
  final String key;

  /// What falls over the home screen: `snow` or `confetti`.
  final String effect;
  final Color primary;
  final Color secondary;
  final Color accent;
  final Color background;

  const FestiveTheme({
    required this.key,
    required this.effect,
    required this.primary,
    required this.secondary,
    required this.accent,
    required this.background,
  });

  /// Pictures shipped with the app, per festival.
  static const _art = {
    'christmas': {
      'left', 'right', 'bottom', 'hat', //
      'sky', 'night', 'holly', 'cap',
      'film_ground', 'film_left', 'film_right', 'video', 'video_still',
    },
    'new_year': {
      'left', 'right', 'sprig', 'bottom', 'hat', //
      'sky', 'night', 'night_title', 'holly', 'cap',
      'film_left', 'film_right', 'video', 'video_still',
    },
  };

  /// One picture of this festival: at the screen's edges (`left`, `right`, `bottom`), on cards (`sprig`, `hat`), for
  /// the full night look (`sky`, `night`, `night_title`, `holly`, `cap`) or round its short film (`video`,
  /// `video_still`, `film_…`). Null when this festival has none.
  String? art(String part) => _art[key]?.contains(part) ?? false
      ? 'assets/images/festive/${key}_$part.webp'
      : null;

  /// Everything shipped for this festival.
  Iterable<String> get pictures => [
    for (final part in _art[key] ?? const <String>{}) art(part)!,
  ];

  /// The plain colour between the night look's sky and scene.
  Color get nightColor =>
      key == 'new_year' ? const Color(0xFF9E0512) : const Color(0xFFA90101);

  /// The shape of this festival's short film, width over height.
  double get filmAspect => key == 'new_year' ? 710 / 388 : 760 / 386;

  /// How the hat sits on a head: its brim's centre as fractions of the hat's own width, and its size next to the
  /// Christmas one.
  ({double x, double y, double size}) get hatFit => key == 'new_year'
      ? (x: .5, y: 1.1, size: .85)
      : (x: .48, y: .644, size: 1);

  static FestiveTheme? fromJson(dynamic json) {
    if (json is! Map || json['key'] == null) return null;
    final c = json['colors'] is Map ? json['colors'] as Map : const {};
    return FestiveTheme(
      key: '${json['key']}',
      effect: '${json['effect'] ?? ''}',
      primary: _color(c['primary'], const Color(0xFFBB2625)),
      secondary: _color(c['secondary'], const Color(0xFF67100B)),
      accent: _color(c['accent'], const Color(0xFFFFC928)),
      background: _color(c['background'], const Color(0xFFFFFFFF)),
    );
  }
}

/// The bonus offer running with it: extra coins and extra plan days.
class FestiveOffer {
  final int paymentCoins;
  final int paymentMinAmount;

  /// Plan price → extra days, dearest plan first.
  final Map<int, int> planDays;

  /// Combo selling price → extra days on every plan inside the combo.
  final Map<int, int> comboDays;

  /// Plan types that get [planDays], and those that earn no [paymentCoins]. Both rules come from the server.
  final Set<String> planTypes;
  final Set<String> noCoinTypes;
  final DateTime? endsOn;

  const FestiveOffer({
    required this.paymentCoins,
    required this.paymentMinAmount,
    required this.planDays,
    this.comboDays = const {},
    this.planTypes = const {},
    this.noCoinTypes = const {},
    this.endsOn,
  });

  /// Stands in for a plan type when asking about a combo.
  static const comboType = 'COMBO';

  int daysFor(String typeCode, double price) {
    if (price != price.roundToDouble()) return 0;
    if (typeCode == comboType) return comboDays[price.toInt()] ?? 0;
    return planTypes.contains(typeCode) ? planDays[price.toInt()] ?? 0 : 0;
  }

  /// Extra coins for paying [price] for this plan.
  int coinsFor(String typeCode, double price) =>
      price <= 0 || price < paymentMinAmount || noCoinTypes.contains(typeCode)
      ? 0
      : paymentCoins;

  static Set<String> _codes(dynamic list) => {
    if (list is List)
      for (final c in list) '$c',
  };

  static Map<int, int> _days(dynamic rows) => {
    if (rows is List)
      for (final r in rows)
        if (r is Map && _int(r['days']) > 0) _int(r['price']): _int(r['days']),
  };

  static FestiveOffer? fromJson(dynamic json) {
    if (json is! Map) return null;
    return FestiveOffer(
      paymentCoins: _int(json['payment_coins']),
      paymentMinAmount: _int(json['payment_min_amount']),
      planDays: _days(json['plan_bonus_days']),
      comboDays: _days(json['combo_bonus_days']),
      planTypes: _codes(json['plan_bonus_types']),
      noCoinTypes: _codes(json['no_coin_types']),
      endsOn: _day(json['ends_on']),
    );
  }
}

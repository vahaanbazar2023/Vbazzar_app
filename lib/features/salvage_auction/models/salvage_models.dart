// Salvage auction data, as the server's /api/v1/salvage-auctions routes send it.
//
// Salvage auctions sell insurance salvage vehicles (accident, flood, fire, theft recovery). They mirror live
// auctions: an auction holds vehicles, bids spend the same bid limit as live auctions (SUBT002 plans and the
// SUBT008 deposit), at most 10 bids per vehicle, a bid in the last 2 minutes extends the auction by 2 minutes.
// Opening them needs the salvage add-on on a running auction access plan (SUBT001).

double? _d(dynamic v) {
  if (v == null) return null;
  if (v is num) return v.toDouble();
  return double.tryParse('$v');
}

int _i(dynamic v, [int fallback = 0]) {
  if (v is int) return v;
  if (v is num) return v.toInt();
  return int.tryParse('${v ?? ''}') ?? fallback;
}

String _s(dynamic v) => v == null ? '' : '$v';

bool _b(dynamic v) => v == true || v == 'true' || v == 1;

bool? _bn(dynamic v) => v == null ? null : _b(v);

/// The server sends IST times with an offset ("2026-12-16T10:00:00+05:30"); shown in device time.
DateTime? _t(dynamic v) {
  if (v == null || '$v'.isEmpty) return null;
  return DateTime.tryParse('$v')?.toLocal();
}

Map<String, dynamic> _m(dynamic v) {
  if (v is Map<String, dynamic>) return v;
  if (v is Map) return v.map((k, val) => MapEntry('$k', val));
  return <String, dynamic>{};
}

List<dynamic> _l(dynamic v) => v is List ? v : const [];

/// The four auction tabs the server knows.
class SalvageTab {
  SalvageTab._();
  static const live = 'live';
  static const upcoming = 'upcoming';
  static const closingToday = 'closing_today';
  static const closed = 'closed';
  static const all = [live, upcoming, closingToday, closed];
}

class SalvagePagination {
  final int total;
  final int page;
  final int pageSize;
  final int totalPages;
  final bool hasNext;

  const SalvagePagination({
    this.total = 0,
    this.page = 1,
    this.pageSize = 20,
    this.totalPages = 0,
    this.hasNext = false,
  });

  factory SalvagePagination.fromJson(dynamic raw) {
    final j = _m(raw);
    return SalvagePagination(
      total: _i(j['total']),
      page: _i(j['page'], 1),
      pageSize: _i(j['page_size'], 20),
      totalPages: _i(j['total_pages']),
      hasNext: _b(j['has_next']),
    );
  }
}

class SalvageAuction {
  final String auctionId;
  final String title;
  final DateTime? startAt;
  final DateTime? endAt;

  /// upcoming | live | closed (worked out by the server from the times).
  final String phase;
  final String vehicleType;
  final String insurerName;
  final String region;
  final String state;
  final String city;
  final String terms;
  final int vehicleCount;

  const SalvageAuction({
    required this.auctionId,
    this.title = '',
    this.startAt,
    this.endAt,
    this.phase = '',
    this.vehicleType = '',
    this.insurerName = '',
    this.region = '',
    this.state = '',
    this.city = '',
    this.terms = '',
    this.vehicleCount = 0,
  });

  factory SalvageAuction.fromJson(dynamic raw) {
    final j = _m(raw);
    return SalvageAuction(
      auctionId: _s(j['auction_id']),
      title: _s(j['auction_title']),
      startAt: _t(j['start_at']),
      endAt: _t(j['end_at']),
      phase: _s(j['phase']),
      vehicleType: _s(j['vehicle_type']),
      insurerName: _s(j['insurer_name']),
      region: _s(j['region']),
      state: _s(j['state']),
      city: _s(j['city']),
      terms: _s(j['terms']),
      vehicleCount: _i(j['vehicle_count']),
    );
  }

  bool get isLive => phase == 'live';
  bool get isUpcoming => phase == 'upcoming';

  /// "City, State" (whatever is set).
  String get place => [city, state].where((e) => e.isNotEmpty).join(', ');
}

class SalvageVehicle {
  final String vehicleId;
  final String auctionId;
  final String make;
  final String model;
  final String variant;
  final int? year;
  final String registrationNo;
  final String chassisNo;
  final String engineNo;
  final String registeredRto;
  final String transmission;
  final String fuelType;
  final int? kilometers;
  final String colour;
  final String owner;

  /// accident | flood | fire | theft_recovery | other
  final String lossType;
  final String insurerName;
  final String claimNumber;
  final String policyNumber;
  final DateTime? accidentDate;

  /// active | cancelled | to_be_cancelled
  final String rcStatus;
  final String damageDescription;
  final bool? isDrivable;
  final bool? salvageCertificateAvailable;
  final double? marketValue;
  final double? minimumPrice;
  final String remarks;
  final String yardName;
  final String yardLocation;
  final String yardCity;
  final String yardState;
  final String contactPersonName;
  final String contactPersonNumber;
  final String parkingCharges;
  final List<String> images;

  // ── auction + this user's bid state ──
  final DateTime? auctionEndAt;
  final String auctionPhase;
  final double bidIncrement;
  final double? currentHighestBid;
  final int bidderCount;
  final double minimumNextBid;
  final double? yourBid;
  final int yourBidCount;
  final int maxBids;
  final bool isHighestBidder;
  final bool isWishlisted;
  final bool isWatchlisted;
  final bool isAutoBidEnabled;

  /// Bid limit the user has left (vehicle-details only).
  final double? availableBidLimit;

  const SalvageVehicle({
    required this.vehicleId,
    this.auctionId = '',
    this.make = '',
    this.model = '',
    this.variant = '',
    this.year,
    this.registrationNo = '',
    this.chassisNo = '',
    this.engineNo = '',
    this.registeredRto = '',
    this.transmission = '',
    this.fuelType = '',
    this.kilometers,
    this.colour = '',
    this.owner = '',
    this.lossType = '',
    this.insurerName = '',
    this.claimNumber = '',
    this.policyNumber = '',
    this.accidentDate,
    this.rcStatus = '',
    this.damageDescription = '',
    this.isDrivable,
    this.salvageCertificateAvailable,
    this.marketValue,
    this.minimumPrice,
    this.remarks = '',
    this.yardName = '',
    this.yardLocation = '',
    this.yardCity = '',
    this.yardState = '',
    this.contactPersonName = '',
    this.contactPersonNumber = '',
    this.parkingCharges = '',
    this.images = const [],
    this.auctionEndAt,
    this.auctionPhase = '',
    this.bidIncrement = 0,
    this.currentHighestBid,
    this.bidderCount = 0,
    this.minimumNextBid = 0,
    this.yourBid,
    this.yourBidCount = 0,
    this.maxBids = 10,
    this.isHighestBidder = false,
    this.isWishlisted = false,
    this.isWatchlisted = false,
    this.isAutoBidEnabled = false,
    this.availableBidLimit,
  });

  factory SalvageVehicle.fromJson(dynamic raw) {
    final j = _m(raw);
    final year = j['year'] == null ? null : _i(j['year']);
    final km = j['kilometers'] == null ? null : _i(j['kilometers']);
    final date = j['accident_date'] == null
        ? null
        : DateTime.tryParse('${j['accident_date']}');
    return SalvageVehicle(
      vehicleId: _s(j['vehicle_id']),
      auctionId: _s(j['auction_id']),
      make: _s(j['make']),
      model: _s(j['model']),
      variant: _s(j['variant']),
      year: year,
      registrationNo: _s(j['registration_no']),
      chassisNo: _s(j['chassis_no']),
      engineNo: _s(j['engine_no']),
      registeredRto: _s(j['registered_rto']),
      transmission: _s(j['transmission']),
      fuelType: _s(j['fuel_type']),
      kilometers: km,
      colour: _s(j['colour']),
      owner: _s(j['owner']),
      lossType: _s(j['loss_type']),
      insurerName: _s(j['insurer_name']),
      claimNumber: _s(j['claim_number']),
      policyNumber: _s(j['policy_number']),
      accidentDate: date,
      rcStatus: _s(j['rc_status']),
      damageDescription: _s(j['damage_description']),
      isDrivable: _bn(j['is_drivable']),
      salvageCertificateAvailable: _bn(j['salvage_certificate_available']),
      marketValue: _d(j['market_value']),
      minimumPrice: _d(j['minimum_price']),
      remarks: _s(j['remarks']),
      yardName: _s(j['yard_name']),
      yardLocation: _s(j['yard_location']),
      yardCity: _s(j['yard_city']),
      yardState: _s(j['yard_state']),
      contactPersonName: _s(j['contact_person_name']),
      contactPersonNumber: _s(j['contact_person_number']),
      parkingCharges: _s(j['parking_charges']),
      images: _l(
        j['images'],
      ).map((e) => '$e').where((e) => e.isNotEmpty).toList(),
      auctionEndAt: _t(j['auction_end_date']),
      auctionPhase: _s(j['auction_phase']),
      bidIncrement: _d(j['bid_increment_amount']) ?? 0,
      currentHighestBid: _d(j['current_highest_bid']),
      bidderCount: _i(j['bidder_count']),
      minimumNextBid: _d(j['minimum_next_bid']) ?? 0,
      yourBid: _d(j['your_bid']),
      yourBidCount: _i(j['user_vehicle_bid_count']),
      maxBids: _i(j['max_user_vehicles_bid_limit'], 10),
      isHighestBidder: _b(j['is_highest_bidder']),
      isWishlisted: _b(j['is_wishlisted']),
      isWatchlisted: _b(j['is_watchlisted']),
      isAutoBidEnabled: _b(j['is_auto_bid_enabled']),
      availableBidLimit: _d(j['available_bid_limit']),
    );
  }

  /// "2019 Maruti Swift VXi"
  String get title => [
    if (year != null) '$year',
    make,
    model,
    variant,
  ].where((e) => e.isNotEmpty).join(' ');

  /// "Maruti Swift", as live auction cards show it (the vehicle ID when unnamed).
  String get name {
    final n = [make, model].where((e) => e.isNotEmpty).join(' ');
    return n.isEmpty ? vehicleId : n;
  }

  /// "MH12AB1234  ·  2019"
  String get regAndYear => [
    registrationNo,
    if (year != null) '$year',
  ].where((e) => e.isNotEmpty).join('  ·  ');

  /// ISO end time, for the countdown badge.
  String get endAtIso => auctionEndAt?.toIso8601String() ?? '';

  /// Whole rupees, rounded up so the amount offered is never below the server's minimum.
  int get nextBid => minimumNextBid.ceil();
  int get bidStep => bidIncrement > 0 ? bidIncrement.ceil() : 500;
  int get startPrice => (minimumPrice ?? minimumNextBid).ceil();
  int get bidsLeft => (maxBids - yourBidCount).clamp(0, maxBids);

  String get yardFullLocation =>
      [yardLocation, yardPlace].where((e) => e.isNotEmpty).join(', ');

  String get yardPlace =>
      [yardCity, yardState].where((e) => e.isNotEmpty).join(', ');

  bool get isLive => auctionPhase == 'live';
  bool get isUpcoming => auctionPhase == 'upcoming';
  bool get hasBid => yourBid != null;
  bool get bidsUsedUp => yourBidCount >= maxBids;

  /// Bidding is open: the auction is live and the user still has bids left.
  bool get canBid => isLive && !bidsUsedUp;

  SalvageVehicle copyWith({
    bool? isWishlisted,
    bool? isWatchlisted,
    bool? isAutoBidEnabled,
  }) {
    return SalvageVehicle(
      vehicleId: vehicleId,
      auctionId: auctionId,
      make: make,
      model: model,
      variant: variant,
      year: year,
      registrationNo: registrationNo,
      chassisNo: chassisNo,
      engineNo: engineNo,
      registeredRto: registeredRto,
      transmission: transmission,
      fuelType: fuelType,
      kilometers: kilometers,
      colour: colour,
      owner: owner,
      lossType: lossType,
      insurerName: insurerName,
      claimNumber: claimNumber,
      policyNumber: policyNumber,
      accidentDate: accidentDate,
      rcStatus: rcStatus,
      damageDescription: damageDescription,
      isDrivable: isDrivable,
      salvageCertificateAvailable: salvageCertificateAvailable,
      marketValue: marketValue,
      minimumPrice: minimumPrice,
      remarks: remarks,
      yardName: yardName,
      yardLocation: yardLocation,
      yardCity: yardCity,
      yardState: yardState,
      contactPersonName: contactPersonName,
      contactPersonNumber: contactPersonNumber,
      parkingCharges: parkingCharges,
      images: images,
      auctionEndAt: auctionEndAt,
      auctionPhase: auctionPhase,
      bidIncrement: bidIncrement,
      currentHighestBid: currentHighestBid,
      bidderCount: bidderCount,
      minimumNextBid: minimumNextBid,
      yourBid: yourBid,
      yourBidCount: yourBidCount,
      maxBids: maxBids,
      isHighestBidder: isHighestBidder,
      isWishlisted: isWishlisted ?? this.isWishlisted,
      isWatchlisted: isWatchlisted ?? this.isWatchlisted,
      isAutoBidEnabled: isAutoBidEnabled ?? this.isAutoBidEnabled,
      availableBidLimit: availableBidLimit,
    );
  }
}

class SalvageVehiclePage {
  final List<SalvageVehicle> vehicles;
  final SalvagePagination pagination;
  final double? availableBidLimit;

  const SalvageVehiclePage({
    this.vehicles = const [],
    this.pagination = const SalvagePagination(),
    this.availableBidLimit,
  });

  factory SalvageVehiclePage.fromJson(dynamic raw) {
    final j = _m(raw);
    return SalvageVehiclePage(
      vehicles: _l(j['vehicles']).map(SalvageVehicle.fromJson).toList(),
      pagination: SalvagePagination.fromJson(j['pagination']),
      availableBidLimit: _d(j['available_bid_limit']),
    );
  }
}

/// One row of My salvage bids / My salvage wins.
class SalvageMyBid {
  final int bidId;
  final String auctionId;
  final String vehicleId;
  final double? amount;
  final int bidCount;

  /// in_progress | approved | rejected | backed_out
  final String bidStatus;

  /// pending | done | failed | insurer_approved
  final String paymentStatus;
  final String winningLetterStatus;
  final DateTime? bidTime;
  final SalvageVehicle? vehicle;

  const SalvageMyBid({
    required this.bidId,
    this.auctionId = '',
    this.vehicleId = '',
    this.amount,
    this.bidCount = 0,
    this.bidStatus = '',
    this.paymentStatus = '',
    this.winningLetterStatus = '',
    this.bidTime,
    this.vehicle,
  });

  factory SalvageMyBid.fromJson(dynamic raw) {
    final j = _m(raw);
    final v = j['vehicle_details'];
    return SalvageMyBid(
      bidId: _i(j['bid_id']),
      auctionId: _s(j['auction_id']),
      vehicleId: _s(j['vehicle_id']),
      amount: _d(j['bidding_amount']),
      bidCount: _i(j['user_vehicle_bid_count']),
      bidStatus: _s(j['bid_status']),
      paymentStatus: _s(j['payment_status']),
      winningLetterStatus: _s(j['winning_letter_status']),
      bidTime: _t(j['bid_time']),
      vehicle: v is Map ? SalvageVehicle.fromJson(v) : null,
    );
  }

  bool get isApproved => bidStatus == 'approved';
  bool get isInProgress => bidStatus == 'in_progress';
}

class SalvageMyBidPage {
  final List<SalvageMyBid> bids;
  final SalvagePagination pagination;

  const SalvageMyBidPage({
    this.bids = const [],
    this.pagination = const SalvagePagination(),
  });

  factory SalvageMyBidPage.fromJson(dynamic raw) {
    final j = _m(raw);
    return SalvageMyBidPage(
      bids: _l(j['bids']).map(SalvageMyBid.fromJson).toList(),
      pagination: SalvagePagination.fromJson(j['pagination']),
    );
  }
}

/// What the server answers to a bid.
class SalvageBidResult {
  final String message;
  final double? yourBid;
  final int bidCount;
  final double? currentHighestBid;
  final bool isHighestBidder;
  final double? remainingBidLimit;
  final bool auctionExtended;
  final int autoBidsTriggered;

  const SalvageBidResult({
    this.message = '',
    this.yourBid,
    this.bidCount = 0,
    this.currentHighestBid,
    this.isHighestBidder = false,
    this.remainingBidLimit,
    this.auctionExtended = false,
    this.autoBidsTriggered = 0,
  });

  factory SalvageBidResult.fromJson(
    dynamic raw, [
    String fallbackMessage = '',
  ]) {
    final j = _m(raw);
    final message = _s(j['message']);
    return SalvageBidResult(
      message: message.isEmpty ? fallbackMessage : message,
      yourBid: _d(j['your_bid']),
      bidCount: _i(j['bid_count'] ?? j['user_vehicle_bid_count']),
      currentHighestBid: _d(j['current_highest_bid']),
      isHighestBidder: _b(j['is_highest_bidder']),
      remainingBidLimit: _d(j['remaining_bid_limit']),
      auctionExtended: _b(j['auction_extended']),
      autoBidsTriggered: _i(j['auto_bids_triggered'] ?? j['auto_bids_placed']),
    );
  }
}

/// The user's bid limit (shared with live auctions) and whether salvage is open for them.
class SalvageBidLimit {
  final double available;
  final bool hasSalvageAccess;

  const SalvageBidLimit({this.available = 0, this.hasSalvageAccess = false});

  factory SalvageBidLimit.fromJson(dynamic raw) {
    final j = _m(raw);
    return SalvageBidLimit(
      available: _d(j['available_bid_limit']) ?? 0,
      hasSalvageAccess: _b(j['has_salvage_access']),
    );
  }
}

/// A rule error from the salvage routes: [code] is the server's error code
/// (SALVAGE_ACCESS_REQUIRED, BID_EXCEEDS_LIMIT, BID_BELOW_MINIMUM ...).
class SalvageApiException implements Exception {
  final String code;
  final String message;

  const SalvageApiException(this.code, this.message);

  bool get isAccessRequired => code == 'SALVAGE_ACCESS_REQUIRED';

  /// The user has no bid limit left or none at all: offer them a bid limit plan.
  bool get needsBidLimit =>
      code == 'BID_EXCEEDS_LIMIT' || code == 'NO_ACTIVE_SUBSCRIPTION';

  @override
  String toString() => message;
}

/// Reads the server envelope `{status, code, message, data, error: {details: {code, message}}}`: returns `data`, or
/// throws [SalvageApiException] for `status: error` (rule errors come back with HTTP 200).
Map<String, dynamic> unwrapSalvageResponse(dynamic body) {
  final j = _m(body);
  if (_s(j['status']) == 'error') {
    final details = _m(_m(j['error'])['details']);
    final code = _s(details['code']).isNotEmpty
        ? _s(details['code'])
        : _s(j['error_code']);
    final message = _s(j['message']).isNotEmpty
        ? _s(j['message'])
        : _s(details['message']);
    throw SalvageApiException(code, message);
  }
  final data = j['data'];
  if (data is List) return {'items': data};
  return _m(data);
}

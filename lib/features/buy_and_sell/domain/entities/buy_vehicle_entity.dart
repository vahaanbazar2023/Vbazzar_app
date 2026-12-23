import '../../../../core/extensions/context_extensions.dart';
import 'vehicle_files.dart';

class BuyVehicleEntity {
  final String id;
  final String categoryCode;
  final String categoryName;
  final String? brandCode;
  final String? brandName;
  final String? model;
  final String? year;
  final String? tonnage;
  final String? kv;
  final String? noOfTyres;

  /// Tyre-master display name for [noOfTyres] (`"6"`, `"Other"`), from `tyres_name`.
  final String? tyresName;

  /// What the seller typed when the tyre count is "Other", from `other_tyre`.
  final String? otherTyre;
  final String? fuelType;
  final String? bodyType;
  final String? state;
  final String? imageUrl;
  final String? status;
  final double? price;
  final String? city;
  final List<String> imageUrls;

  /// Vehicle photos from `vehicle_files` (file_type `image`) — the gallery.
  final List<String> vehicleFileUrls;

  /// RC / insurance files. The backend only sends them to users with the
  /// Vehicle Details Access plan (or the seller); see [galleryDocuments].
  final List<VehicleDocument> documents;

  /// Owner's mobile number from `user_info.mobile`.
  /// Only non-null when [ownerDetailsAccess] == "yes".
  final String? sellerPhone;

  /// Whether the current user has already bought access to this vehicle's
  /// owner contact. "yes" = phone already unlocked, "no" = needs subscription.
  final String? ownerDetailsAccess;

  /// Whether the API has granted vehicle details access to this user for this vehicle.
  /// "yes" = registration/chassis visible, "no" = locked.
  final String? vehicleDetailsAccess;

  /// Vehicle registration number — only visible when vehicleDetailsAccess == "yes".
  final String? registrationNumber;

  /// Vehicle chassis number — only visible when vehicleDetailsAccess == "yes".
  final String? chassisNumber;

  /// Per-category plan code used when subscribing for owner contact.
  final String? categoryPlan;

  /// Subscription amount (₹) for this vehicle's owner-contact plan.
  final double? subscriptionAmount;

  /// Whether the current user has already requested an inspection.
  /// "yes" = already requested, "no" = not yet.
  final String inspectionRequested;

  /// Odometer reading and document flags. Null when the API didn't send them.
  final String? odometer;
  final bool? fitness;
  final bool? insurance;
  final bool? originalInvoice;
  final bool? gstApplicability;

  /// API `is_interested == "yes"` — user already showed interest (heart filled).
  final bool isInterested;

  const BuyVehicleEntity({
    required this.id,
    required this.categoryCode,
    required this.categoryName,
    this.brandCode,
    this.brandName,
    this.model,
    this.year,
    this.tonnage,
    this.kv,
    this.noOfTyres,
    this.tyresName,
    this.otherTyre,
    this.fuelType,
    this.bodyType,
    this.state,
    this.imageUrl,
    this.status,
    this.price,
    this.city,
    this.imageUrls = const [],
    this.vehicleFileUrls = const [],
    this.documents = const [],
    this.sellerPhone,
    this.ownerDetailsAccess,
    this.vehicleDetailsAccess,
    this.registrationNumber,
    this.chassisNumber,
    this.categoryPlan,
    this.subscriptionAmount,
    this.inspectionRequested = 'no',
    this.odometer,
    this.fitness,
    this.insurance,
    this.originalInvoice,
    this.gstApplicability,
    this.isInterested = false,
  });

  /// True if inspection has already been requested for this vehicle.
  bool get isInspectionRequested => inspectionRequested.toLowerCase() == 'yes';

  /// Returns true when the owner's phone is already accessible.
  bool get hasOwnerAccess => ownerDetailsAccess?.toLowerCase() == 'yes';

  /// Returns true when vehicle details (reg no, chassis) are accessible.
  bool get hasVehicleDetailsAccess =>
      vehicleDetailsAccess?.toLowerCase() == 'yes';

  /// Backward-compatible alias used by some views.
  String get sbVehicleId => id;

  /// Backward-compatible alias for year as int.
  int get manufacturingYear => int.tryParse(year ?? '') ?? 0;

  /// RC / insurance files that are images — shown after the photos in the
  /// detail screen gallery. Empty without the Vehicle Details Access plan.
  List<VehicleDocument> get galleryDocuments {
    final photos = allImageUrls.toSet();
    return [
      for (final d in documents)
        if (!d.isPdf && !photos.contains(d.url)) d,
    ];
  }

  /// RC / insurance PDFs — shown as buttons, since the gallery shows images.
  List<VehicleDocument> get pdfDocuments => [
    for (final d in documents)
      if (d.isPdf) d,
  ];

  /// All image URLs merged (vehicle files first, then additional imageUrls).
  List<String> get allImageUrls {
    final all = <String>{...vehicleFileUrls, ...imageUrls}.toList();
    if (all.isEmpty && imageUrl != null && imageUrl!.isNotEmpty) {
      all.add(imageUrl!);
    }
    return all;
  }

  /// Formatted price string with Indian comma formatting, e.g. "₹25,00,000".
  String get formattedPrice {
    if (price == null || price! <= 0) return appL10n.sparePriceOnRequest;
    return '₹${_formatNumber(price!.toInt())}';
  }

  /// Price for buyer-facing screens: full when [hasVehicleDetailsAccess],
  /// otherwise only the first digit is shown, e.g. "₹2x,xx,xxx".
  String get displayPrice {
    final full = formattedPrice;
    if (hasVehicleDetailsAccess || price == null || price! <= 0) return full;
    var seenDigit = false;
    return full.replaceAllMapped(RegExp(r'\d'), (m) {
      if (!seenDigit) {
        seenDigit = true;
        return m[0]!;
      }
      return 'x';
    });
  }

  /// Indian number formatting — inserts commas at thousands, then every 2 digits.
  static String _formatNumber(int n) {
    if (n <= 0) return '0';
    final s = n.toString();
    if (s.length <= 3) return s;

    final last3 = s.substring(s.length - 3);
    final rest = s.substring(0, s.length - 3);

    final buffer = StringBuffer();
    int count = 0;
    for (int i = rest.length - 1; i >= 0; i--) {
      if (count > 0 && count % 2 == 0) buffer.write(',');
      buffer.write(rest[i]);
      count++;
    }
    final prefix = buffer.toString().split('').reversed.join();
    return '$prefix,$last3';
  }

  /// Build a BuyVehicleEntity from the GET /sell-buy/vehicle/{id} response.
  /// Used for deep-link navigation where only the vehicle ID is known.
  factory BuyVehicleEntity.fromSingleVehicleJson(Map<String, dynamic> j) {
    final files = VehicleFiles.fromJson(j['vehicle_files']);

    return BuyVehicleEntity(
      id: (j['sb_vehicle_id'] as String?) ?? '',
      categoryCode: (j['category_code'] as String?) ?? '',
      categoryName: (j['category_name'] as String?) ?? '',
      brandCode: j['brand_code'] as String?,
      brandName: j['brand_name'] as String?,
      model: j['asset_desc_or_model'] as String?,
      year: j['manufacturing_year']?.toString(),
      noOfTyres: j['no_of_tyres'] as String?,
      tyresName: j['tyres_name']?.toString(),
      otherTyre: j['other_tyre']?.toString(),
      fuelType: j['fuel_type'] as String?,
      bodyType: j['body_type'] as String?,
      state: j['state_name'] as String?,
      city: j['city_name'] as String?,
      price: (j['price'] as num?)?.toDouble(),
      status: j['status'] as String?,
      vehicleFileUrls: files.photoUrls,
      documents: files.documents,
      inspectionRequested: 'no',
      odometer: j['odometer']?.toString(),
      fitness: parseFlag(j['fitness']),
      insurance: parseFlag(j['insurance']),
      originalInvoice: parseFlag(j['original_invoice']),
      gstApplicability: parseFlag(j['gst_applicability']),
      isInterested: parseFlag(j['is_interested']) ?? false,
    );
  }

  /// No. of tyres for display: `tyre_6` reads as "6" and "Other" as the seller's own text,
  /// never the raw tyre code. Null when the listing has no tyre count.
  String? get noOfTyresLabel => tyreLabel(noOfTyres, tyresName, otherTyre);

  static String? tyreLabel(String? code, String? name, String? other) {
    final c = code?.trim() ?? '';
    if (c.isEmpty) return null;
    final n = name?.trim() ?? '';
    final o = other?.trim() ?? '';
    final isOther =
        c.toLowerCase().contains('other') || n.toLowerCase() == 'other';
    if (isOther && o.isNotEmpty) return o;
    if (n.isNotEmpty) return n;
    final m = RegExp(r'^tyres?_(\d+)$', caseSensitive: false).firstMatch(c);
    if (m != null) return m.group(1);
    if (isOther) return 'Other';
    return c;
  }

  /// Lenient bool parser for API flags (true/'true'/'yes'/1). Null if absent.
  static bool? parseFlag(dynamic v) {
    if (v == null) return null;
    if (v is bool) return v;
    final s = v.toString().toLowerCase();
    if (s.isEmpty) return null;
    return s == 'true' || s == 'yes' || s == '1';
  }
}

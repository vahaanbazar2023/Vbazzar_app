// Paid vehicle reports (RC details, challan details, valuation): models for
// /api/v1/vehicle-lookup. Each report is bought on its own; several can be
// ticked and paid together in one PayU payment.

import '../../payment/models/payment_models.dart';

enum VehicleReportType {
  rc('rc'),
  challan('challan'),
  valuation('valuation');

  const VehicleReportType(this.apiKey);
  final String apiKey;

  static VehicleReportType? fromApi(String? v) {
    for (final t in values) {
      if (t.apiKey == v) return t;
    }
    return null;
  }
}

String _str(dynamic v) => v == null ? '' : v.toString();
double _num(dynamic v) => v is num ? v.toDouble() : double.tryParse(_str(v)) ?? 0;
DateTime? _date(dynamic v) => v == null ? null : DateTime.tryParse(v.toString());

/// Upper-case, no spaces / dashes: 'ts 07-gk 7653' -> 'TS07GK7653'.
String normalizeVehicleNumber(String v) => v.toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '');

bool isValidVehicleNumber(String v) {
  final n = normalizeVehicleNumber(v);
  return RegExp(r'^(?=.*[A-Z])(?=.*\d)[A-Z0-9]{6,11}$').hasMatch(n);
}

/// One report as offered for a vehicle (from /status).
class VehicleReportOffer {
  final VehicleReportType type;
  final String title;
  final bool available;
  final double price;
  final bool purchased;
  final DateTime? accessUntil;

  const VehicleReportOffer({
    required this.type,
    required this.title,
    required this.available,
    required this.price,
    required this.purchased,
    this.accessUntil,
  });

  factory VehicleReportOffer.fromJson(VehicleReportType type, Map<String, dynamic> j) => VehicleReportOffer(
        type: type,
        title: _str(j['title']),
        available: j['available'] == true,
        price: _num(j['price']),
        purchased: j['purchased'] == true,
        accessUntil: _date(j['access_until']),
      );
}

class VehicleReportStatus {
  final String vehicleNumber;
  final int accessDays;
  final Map<VehicleReportType, VehicleReportOffer> offers;

  const VehicleReportStatus({required this.vehicleNumber, required this.accessDays, required this.offers});

  factory VehicleReportStatus.fromJson(Map<String, dynamic> j) {
    final reports = (j['reports'] as Map?) ?? {};
    final offers = <VehicleReportType, VehicleReportOffer>{};
    for (final t in VehicleReportType.values) {
      final r = reports[t.apiKey];
      if (r is Map) offers[t] = VehicleReportOffer.fromJson(t, Map<String, dynamic>.from(r));
    }
    return VehicleReportStatus(
      vehicleNumber: _str(j['vehicle_number']),
      accessDays: (j['access_days'] as num?)?.toInt() ?? 30,
      offers: offers,
    );
  }

  List<VehicleReportType> get purchasedTypes =>
      [for (final o in offers.values) if (o.purchased) o.type];
}

/// The answer of /{vehicle}/{rc|challan|valuation}.
class VehicleReportResult {
  final VehicleReportType type;
  final String status; // found | not_found | unavailable
  final String? message;
  final Map<String, dynamic> data;
  final DateTime? fetchedAt;
  final bool stale;

  const VehicleReportResult({
    required this.type,
    required this.status,
    this.message,
    required this.data,
    this.fetchedAt,
    this.stale = false,
  });

  bool get found => status == 'found';

  factory VehicleReportResult.fromJson(VehicleReportType type, Map<String, dynamic> j) => VehicleReportResult(
        type: type,
        status: _str(j['status']),
        message: j['message']?.toString(),
        data: j['data'] is Map ? Map<String, dynamic>.from(j['data'] as Map) : const {},
        fetchedAt: _date(j['fetched_at']),
        stale: j['stale'] == true,
      );
}

/// A report the user has (paid or given free by an admin), from /my-purchases.
class VehicleReportPurchase {
  final String purchaseId;
  final String vehicleNumber;
  final VehicleReportType? type; // null = older bundle purchase that covers every report
  final double amount;
  final String? source;
  final DateTime? paidAt;
  final DateTime? accessUntil;
  final bool active;

  const VehicleReportPurchase({
    required this.purchaseId,
    required this.vehicleNumber,
    required this.type,
    required this.amount,
    this.source,
    this.paidAt,
    this.accessUntil,
    required this.active,
  });

  bool get isGift => source == 'admin_grant';

  factory VehicleReportPurchase.fromJson(Map<String, dynamic> j) => VehicleReportPurchase(
        purchaseId: _str(j['purchase_id']),
        vehicleNumber: _str(j['vehicle_number']),
        type: VehicleReportType.fromApi(_str(j['report_type'])),
        amount: _num(j['amount']),
        source: j['source']?.toString(),
        paidAt: _date(j['paid_at']),
        accessUntil: _date(j['access_until']),
        active: j['active'] == true,
      );
}

/// The answer of POST /purchase.
class VehicleReportCheckout {
  final bool alreadyPurchased;
  final double amount;
  final String planCode;
  final PaymentData? payment;

  const VehicleReportCheckout({
    required this.alreadyPurchased,
    required this.amount,
    required this.planCode,
    this.payment,
  });

  factory VehicleReportCheckout.fromJson(Map<String, dynamic> j) {
    final already = j['already_purchased'] == true;
    final form = j['payu_form_data'];
    return VehicleReportCheckout(
      alreadyPurchased: already,
      amount: _num(j['amount']),
      planCode: form is Map ? _str(form['udf2']) : '',
      payment: already || form is! Map ? null : PaymentData.fromJson(j),
    );
  }
}

/// A failed API call with the backend's message (and HTTP-ish code from the body).
class VehicleReportException implements Exception {
  final String message;
  final int code;
  const VehicleReportException(this.message, {this.code = 0});

  bool get notPurchased => code == 402;

  @override
  String toString() => message;
}

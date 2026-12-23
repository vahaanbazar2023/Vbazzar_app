import 'package:flutter/foundation.dart';

import '../../domain/entities/buy_vehicle_entity.dart';
import '../../domain/entities/vehicle_files.dart';

class BuyVehicleModel extends BuyVehicleEntity {
  const BuyVehicleModel({
    required super.id,
    required super.categoryCode,
    required super.categoryName,
    super.brandCode,
    super.brandName,
    super.model,
    super.year,
    super.tonnage,
    super.kv,
    super.noOfTyres,
    super.tyresName,
    super.otherTyre,
    super.fuelType,
    super.bodyType,
    super.state,
    super.imageUrl,
    super.status,
    super.price,
    super.city,
    super.imageUrls,
    super.vehicleFileUrls,
    super.documents,
    super.sellerPhone,
    super.ownerDetailsAccess,
    super.vehicleDetailsAccess,
    super.registrationNumber,
    super.chassisNumber,
    super.categoryPlan,
    super.subscriptionAmount,
    super.inspectionRequested,
    super.odometer,
    super.fitness,
    super.insurance,
    super.originalInvoice,
    super.gstApplicability,
    super.isInterested,
  });

  factory BuyVehicleModel.fromJson(Map<String, dynamic> json) {
    // vehicle_files: photos go to the gallery; RC / insurance are documents.
    final files = VehicleFiles.fromJson(json['vehicle_files']);
    final vehicleFiles = files.photoUrls;

    // Parse additional image URLs
    final images = <String>[];
    if (json['image_urls'] is List) {
      for (final url in json['image_urls'] as List) {
        if (url is String && url.isNotEmpty) {
          images.add(url);
        }
      }
    }

    debugPrint(
      '🚚 BuyVehicleModel flags: odometer=${json['odometer']} fitness=${json['fitness']} '
      'insurance=${json['insurance']} original_invoice=${json['original_invoice']} '
      'gst_applicability=${json['gst_applicability']}',
    );

    return BuyVehicleModel(
      id: json['sb_vehicle_id']?.toString() ?? json['id']?.toString() ?? '',
      categoryCode: json['category_code']?.toString() ?? '',
      categoryName: json['category_name']?.toString() ?? '',
      brandCode: json['brand_code']?.toString(),
      brandName: json['brand_name']?.toString(),
      model: json['model']?.toString() ?? json['model_name']?.toString(),
      year: json['manufacturing_year']?.toString() ?? json['year']?.toString(),
      tonnage: json['tonnage']?.toString(),
      kv: json['kv']?.toString(),
      noOfTyres: json['no_of_tyres']?.toString(),
      tyresName: json['tyres_name']?.toString(),
      otherTyre: json['other_tyre']?.toString(),
      fuelType: json['fuel_type']?.toString(),
      bodyType: json['body_type']?.toString(),
      state: json['state']?.toString() ?? json['state_name']?.toString(),
      city: json['city']?.toString() ?? json['city_name']?.toString(),
      imageUrl:
          json['image_url']?.toString() ?? json['primary_image']?.toString(),
      status: json['status']?.toString(),
      price: json['price'] is num ? (json['price'] as num).toDouble() : null,
      imageUrls: images,
      vehicleFileUrls: vehicleFiles,
      documents: files.documents,
      // Owner phone from user_info.mobile — only meaningful when
      // owner_details_access == "yes"
      sellerPhone:
          (json['user_info'] as Map<String, dynamic>?)?['mobile']?.toString() ??
          json['seller_phone']?.toString() ??
          json['owner_mobile']?.toString(),
      ownerDetailsAccess: json['owner_details_access']?.toString(),
      vehicleDetailsAccess: json['vehicle_details_access']?.toString(),
      registrationNumber:
          json['registration_number']?.toString() ?? json['reg_no']?.toString(),
      chassisNumber:
          json['chassis_number']?.toString() ?? json['chassis_no']?.toString(),
      categoryPlan: json['category_plan']?.toString(),
      subscriptionAmount: json['subscription_amount'] is num
          ? (json['subscription_amount'] as num).toDouble()
          : double.tryParse(json['subscription_amount']?.toString() ?? ''),
      inspectionRequested: json['inspection_requested']?.toString() ?? 'no',
      odometer: json['odometer']?.toString(),
      fitness: BuyVehicleEntity.parseFlag(json['fitness']),
      insurance: BuyVehicleEntity.parseFlag(json['insurance']),
      originalInvoice: BuyVehicleEntity.parseFlag(json['original_invoice']),
      gstApplicability: BuyVehicleEntity.parseFlag(json['gst_applicability']),
      isInterested: BuyVehicleEntity.parseFlag(json['is_interested']) ?? false,
    );
  }
}

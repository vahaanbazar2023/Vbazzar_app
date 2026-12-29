import 'package:flutter/foundation.dart';
import 'package:get/get.dart';

import '../../../core/extensions/context_extensions.dart';
import '../../../core/network/endpoints/api_endpoints.dart';
import '../../../core/network/network_service.dart';
import '../../auction/controllers/vehicle_listing_controller.dart';
import '../../auction/domain/entities/auction_entity.dart';
import '../../auction/widgets/auction_filter_sheet.dart';
import '../views/salvage_widgets.dart';

/// Filters of the salvage list for the shared filter sheet: loss type in place of the category, insurer in place of the
/// bank, and the same state and city.
class SalvageFilters implements AuctionFilterSource {
  SalvageFilters({
    required this.vehicleType,
    required this.tab,
    required this.onApply,
  });

  final String vehicleType;
  final String Function() tab;
  final VoidCallback onApply;

  static const lossTypes = [
    'total_loss',
    'partial_loss',
    'flood',
    'fire',
    'theft_recovered',
    'other',
  ];

  @override
  final categories = <Map<String, String>>[].obs;
  @override
  final statesByRegion = <StateByRegionEntity>[].obs;
  @override
  final cities = <Map<String, String>>[].obs;
  @override
  final banks = <String>[].obs;
  @override
  final selectedCategory = RxnString();
  @override
  final selectedState = Rxn<StateByRegionEntity>();
  @override
  final selectedCity = Rxn<Map<String, String>>();
  @override
  final selectedBank = RxnString();
  @override
  final isLoadingCategories = false.obs;
  @override
  final isLoadingStatesByRegion = false.obs;
  @override
  final isLoadingCities = false.obs;
  @override
  final isLoadingBanks = false.obs;

  VoidCallback _restore = () {};
  int _insurersSeq = 0;

  @override
  bool get hasActiveFilters =>
      selectedCategory.value != null ||
      selectedState.value != null ||
      selectedCity.value != null ||
      selectedBank.value != null;

  Future<void> load() async {
    categories.assignAll([
      for (final t in lossTypes)
        {'value': t, 'label': salvageLossLabel(appL10n, t)},
    ]);
    await Future.wait([_fetchStates(), fetchInsurers()]);
  }

  static List<Map> _rows(Object? body, String key) {
    final data = body is Map ? body['data'] : null;
    final list = data is Map ? data[key] : data;
    return list is List ? list.whereType<Map>().toList() : const [];
  }

  Future<void> _fetchStates() async {
    isLoadingStatesByRegion.value = true;
    try {
      final res = await Get.find<NetworkService>().get(ApiEndpoints.states);
      statesByRegion.assignAll([
        for (final e in _rows(res.data, 'states'))
          StateByRegionEntity(
            stateId: '${e['state_id'] ?? ''}',
            stateName: '${e['state_name'] ?? ''}',
            regionId: '${e['region_id'] ?? ''}',
          ),
      ]);
    } catch (e) {
      debugPrint('⚠️ [SalvageFilters.states] $e');
    } finally {
      isLoadingStatesByRegion.value = false;
    }
  }

  /// Insurers with vehicles in this category on the open tab. One already picked stays listed.
  Future<void> fetchInsurers() async {
    final seq = ++_insurersSeq;
    isLoadingBanks.value = true;
    try {
      final res = await Get.find<NetworkService>().get(
        ApiEndpoints.salvageInsurers,
        queryParameters: {
          'tab': tab(),
          if (vehicleType.isNotEmpty) 'vehicle_type': vehicleType,
        },
      );
      if (seq != _insurersSeq) return; // the tab changed meanwhile
      final picked = selectedBank.value;
      banks.assignAll({
        for (final e in _rows(res.data, 'insurers'))
          if ('${e['insurer_name'] ?? ''}'.trim().isNotEmpty)
            '${e['insurer_name']}'.trim(),
        ?picked,
      });
    } catch (e) {
      debugPrint('⚠️ [SalvageFilters.insurers] $e');
    } finally {
      if (seq == _insurersSeq) isLoadingBanks.value = false;
    }
  }

  @override
  void onFilterStateSelected(StateByRegionEntity? state) {
    if (state?.stateId == selectedState.value?.stateId) return;
    selectedState.value = state;
    selectedCity.value = null;
    cities.clear();
    if (state != null && state.stateId.isNotEmpty) fetchCities(state.stateId);
  }

  @override
  Future<void> fetchCities(String stateId) async {
    isLoadingCities.value = true;
    try {
      final res = await Get.find<NetworkService>().get(
        ApiEndpoints.cities,
        queryParameters: {'state_id': stateId},
      );
      if (selectedState.value?.stateId != stateId) return; // changed meanwhile
      cities.assignAll(VehicleListingController.parseCities(res.data));
    } catch (e) {
      debugPrint('⚠️ [SalvageFilters.cities] $e');
    } finally {
      isLoadingCities.value = false;
    }
  }

  @override
  void backupCurrentFilters() {
    final (kind, state, city, seller) = (
      selectedCategory.value,
      selectedState.value,
      selectedCity.value,
      selectedBank.value,
    );
    final stateCities = cities.toList();
    _restore = () {
      selectedCategory.value = kind;
      selectedState.value = state;
      selectedCity.value = city;
      selectedBank.value = seller;
      cities.assignAll(stateCities);
    };
  }

  @override
  void restoreFilters() => _restore();

  @override
  void applyFilters() => onApply();

  @override
  void resetFilters() {
    selectedCategory.value = null;
    selectedState.value = null;
    selectedCity.value = null;
    selectedBank.value = null;
    cities.clear();
    onApply();
  }
}

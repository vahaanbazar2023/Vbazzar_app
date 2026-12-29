import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/design_system/design_system.dart';
import '../../../core/extensions/context_extensions.dart';
import '../domain/entities/auction_entity.dart';

/// The filters of a vehicle list, as the filter sheet needs them.
abstract interface class AuctionFilterSource {
  RxList<Map<String, String>> get categories;
  RxList<StateByRegionEntity> get statesByRegion;
  RxList<Map<String, String>> get cities;
  RxList<String> get banks;

  RxnString get selectedCategory;
  Rxn<StateByRegionEntity> get selectedState;
  Rxn<Map<String, String>> get selectedCity;
  RxnString get selectedBank;

  RxBool get isLoadingCategories;
  RxBool get isLoadingStatesByRegion;
  RxBool get isLoadingCities;
  RxBool get isLoadingBanks;

  bool get hasActiveFilters;
  void backupCurrentFilters();
  void restoreFilters();
  void applyFilters();
  void resetFilters();
  void onFilterStateSelected(StateByRegionEntity? state);
  Future<void> fetchCities(String stateId);
}

// ─────────────────────────────────────────────────────────────────────────────
// Filter bottom sheet: Category, State, City, Client Name (bank)
// One searchable box per filter (CustomAutocompleteField): type to search, pick a match
// ─────────────────────────────────────────────────────────────────────────────

class AuctionFilterSheet extends StatefulWidget {
  final AuctionFilterSource ctrl;

  /// What the first and last box filter on, when not category and bank.
  final ({String label, String all, IconData icon})? kind;
  final ({String label, String all, IconData icon})? seller;

  const AuctionFilterSheet({
    super.key,
    required this.ctrl,
    this.kind,
    this.seller,
  });

  static Future<void> show(
    BuildContext context,
    AuctionFilterSource ctrl, {
    ({String label, String all, IconData icon})? kind,
    ({String label, String all, IconData icon})? seller,
  }) {
    ctrl.backupCurrentFilters();
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) =>
          AuctionFilterSheet(ctrl: ctrl, kind: kind, seller: seller),
    );
  }

  @override
  State<AuctionFilterSheet> createState() => _AuctionFilterSheetState();
}

class _AuctionFilterSheetState extends State<AuctionFilterSheet> {
  AuctionFilterSource get ctrl => widget.ctrl;

  // One text box per filter: type to search, pick from the matches.
  late final TextEditingController _categoryText;
  late final TextEditingController _stateText;
  late final TextEditingController _cityText;
  late final TextEditingController _bankText;

  /// Same field height as the Buy & Sell, Insurance and Finance forms.
  double get _fieldHeight => 40.h;

  @override
  void initState() {
    super.initState();
    _categoryText = TextEditingController(
      text: _categoryLabel(ctrl.selectedCategory.value),
    );
    _stateText = TextEditingController(
      text: ctrl.selectedState.value?.stateName ?? '',
    );
    _cityText = TextEditingController(
      text: ctrl.selectedCity.value?['city_name'] ?? '',
    );
    _bankText = TextEditingController(text: ctrl.selectedBank.value ?? '');
    // Re-opened with a state already picked: make sure its cities are there.
    final st = ctrl.selectedState.value;
    if (st != null && ctrl.cities.isEmpty && st.stateId.isNotEmpty) {
      ctrl.fetchCities(st.stateId);
    }
  }

  @override
  void dispose() {
    _categoryText.dispose();
    _stateText.dispose();
    _cityText.dispose();
    _bankText.dispose();
    super.dispose();
  }

  String _categoryLabel(String? value) {
    if (value == null || value.isEmpty) return '';
    for (final c in ctrl.categories) {
      if (c['value'] == value) return _categoryName(c);
    }
    return value;
  }

  static String _categoryName(Map<String, String> c) {
    final label = c['label'] ?? '';
    return label.isNotEmpty ? label : (c['value'] ?? '');
  }

  @override
  Widget build(BuildContext context) {
    // Lift the sheet above the keyboard while typing in a filter box.
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Container(
        height: MediaQuery.of(context).size.height * 0.62,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24.r)),
        ),
        child: Column(
          children: [
            // Handle
            Container(
              margin: EdgeInsets.only(top: 12.h),
              width: 40.w,
              height: 4.h,
              decoration: BoxDecoration(
                color: AppColors.grey300,
                borderRadius: BorderRadius.circular(2.r),
              ),
            ),
            // Header
            Padding(
              padding: EdgeInsets.fromLTRB(16.w, 16.h, 16.w, 8.h),
              child: Row(
                children: [
                  Icon(
                    Icons.tune_rounded,
                    color: AppColors.primary,
                    size: 22.r,
                  ),
                  SizedBox(width: 8.w),
                  Expanded(
                    child: Text(
                      context.l10n.filterAuctions,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'Montserrat',
                        fontSize: 17.sp,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Obx(
                    () => ctrl.hasActiveFilters
                        ? GestureDetector(
                            onTap: () {
                              ctrl.resetFilters();
                              Get.back();
                            },
                            child: Text(
                              context.l10n.clearFilters,
                              style: TextStyle(
                                fontFamily: 'Montserrat',
                                fontSize: 13.sp,
                                color: AppColors.error,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          )
                        : const SizedBox(),
                  ),
                ],
              ),
            ),
            Divider(height: 1, color: AppColors.grey200),
            Expanded(
              child: SingleChildScrollView(
                padding: EdgeInsets.all(16.w),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Category
                    Obx(
                      () => CustomAutocompleteField<Map<String, String>>(
                        controller: _categoryText,
                        options: ctrl.categories
                            .where((c) => (c['value'] ?? '').isNotEmpty)
                            .toList(),
                        label: widget.kind?.label ?? context.l10n.category,
                        placeholder:
                            widget.kind?.all ?? context.l10n.aucAllCategories,
                        prefixIcon:
                            widget.kind?.icon ?? Icons.category_outlined,
                        height: _fieldHeight,
                        isLoading: ctrl.isLoadingCategories.value,
                        displayStringForOption: _categoryName,
                        onSelected: (c) =>
                            ctrl.selectedCategory.value = c?['value'],
                        searchHint: context.l10n.coreSearchEllipsis,
                      ),
                    ),
                    SizedBox(height: 20.h),

                    // State
                    Obx(
                      () => CustomAutocompleteField<StateByRegionEntity>(
                        controller: _stateText,
                        options: ctrl.statesByRegion.toList(),
                        label: context.l10n.state,
                        placeholder: context.l10n.aucAllStates,
                        prefixIcon: Icons.location_city_outlined,
                        isLoading: ctrl.isLoadingStatesByRegion.value,
                        height: _fieldHeight,
                        displayStringForOption: (s) => s.stateName,
                        onSelected: (s) {
                          if (s?.stateId != ctrl.selectedState.value?.stateId) {
                            _cityText.clear();
                          }
                          ctrl.onFilterStateSelected(s);
                        },
                        searchHint: context.l10n.coreSearchEllipsis,
                      ),
                    ),
                    SizedBox(height: 20.h),

                    // City: the chosen state's cities (GET /location/cities).
                    Obx(() {
                      final hasState = ctrl.selectedState.value != null;
                      return CustomAutocompleteField<Map<String, String>>(
                        controller: _cityText,
                        options: ctrl.cities.toList(),
                        label: context.l10n.city,
                        placeholder: hasState
                            ? context.l10n.aucAllCities
                            : context.l10n.aucSelectStateFirst,
                        prefixIcon: Icons.location_on_outlined,
                        isLoading: ctrl.isLoadingCities.value,
                        enabled: hasState,
                        height: _fieldHeight,
                        displayStringForOption: (c) => c['city_name'] ?? '',
                        onSelected: (c) => ctrl.selectedCity.value = c,
                        searchHint: context.l10n.coreSearchEllipsis,
                      );
                    }),
                    SizedBox(height: 20.h),

                    // Bank Name (bank / NBFC): only banks live in this
                    // category and tab, so every choice has vehicles to show.
                    Obx(
                      () => CustomAutocompleteField<String>(
                        controller: _bankText,
                        options: ctrl.banks.toList(),
                        label: widget.seller?.label ?? context.l10n.aucBankName,
                        placeholder: widget.seller?.all ?? 'All Banks',
                        prefixIcon:
                            widget.seller?.icon ??
                            Icons.account_balance_outlined,
                        isLoading: ctrl.isLoadingBanks.value,
                        height: _fieldHeight,
                        displayStringForOption: (b) => b,
                        onSelected: (b) => ctrl.selectedBank.value = b,
                        searchHint: context.l10n.coreSearchEllipsis,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            // Apply / Cancel buttons — lifted above the Android navigation bar
            // (3-button / gesture bar) so they are never hidden behind it.
            Padding(
              padding: EdgeInsets.fromLTRB(
                16.w,
                8.h,
                16.w,
                16.h + MediaQuery.of(context).viewPadding.bottom,
              ),
              // Same compact, centred pair as the Buy & Sell filter sheet.
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  GradientButton.outlined(
                    text: context.l10n.cancel,
                    onPressed: () {
                      ctrl.restoreFilters();
                      Get.back();
                    },
                    width: 140.w,
                    height: 36.h,
                    fontSize: 14.sp,
                  ),
                  SizedBox(width: 12.w),
                  GradientButton.filled(
                    text: context.l10n.aucApply,
                    onPressed: () {
                      ctrl.applyFilters();
                      Get.back();
                    },
                    width: 140.w,
                    height: 36.h,
                    fontSize: 14.sp,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

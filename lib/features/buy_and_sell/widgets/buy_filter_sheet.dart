import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/design_system/loaders/app_shimmer.dart';
import '../../../core/design_system/molecules/custom_autocomplete_field.dart';
import '../../../core/design_system/molecules/gradient_button.dart';
import '../../../core/design_system/molecules/inline_dropdown_field.dart';
import '../controllers/vehicle_detail_controller.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Entry point — call this to open the filter sheet
// ─────────────────────────────────────────────────────────────────────────────

void showBuyFilterSheet(BuildContext context, BuyVehicleController controller) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (_) => BuyFilterSheet(controller: controller),
  );
}

// ─────────────────────────────────────────────────────────────────────────────
// BuyFilterSheet — dynamic height, wraps content exactly
// ─────────────────────────────────────────────────────────────────────────────

class BuyFilterSheet extends StatefulWidget {
  final BuyVehicleController controller;
  const BuyFilterSheet({super.key, required this.controller});

  @override
  State<BuyFilterSheet> createState() => _BuyFilterSheetState();
}

class _BuyFilterSheetState extends State<BuyFilterSheet> {
  late Map<String, String> _labels; // display labels
  late Map<String, String> _values; // API values

  @override
  void initState() {
    super.initState();
    _labels = {};
    _values = {};
    for (final e in widget.controller.appliedFilters.entries) {
      _values[e.key] = e.value.toString();
      _labels[e.key] = e.value.toString();
    }
  }

  void _select(String key, String label, String value) => setState(() {
    _labels[key] = label;
    _values[key] = value;
  });

  void _clear(String key) => setState(() {
    _labels.remove(key);
    _values.remove(key);
  });

  void _apply() {
    final toRemove = widget.controller.appliedFilters.keys
        .where((k) => !_values.containsKey(k))
        .toList();
    for (final k in toRemove) widget.controller.applyFilter(k, null);
    for (final e in _values.entries)
      widget.controller.applyFilter(e.key, e.value);
    widget.controller.applyFiltersAndFetch();
    Navigator.pop(context);
  }

  /// Clears every filter and reloads the full list, as the auction filter sheet's Reset does.
  void _resetAndApply() {
    _labels.clear();
    _values.clear();
    _apply();
  }

  @override
  Widget build(BuildContext context) {
    final bottomPad = MediaQuery.of(context).padding.bottom;
    // Push sheet up when keyboard is visible
    final keyboardHeight = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.only(bottom: keyboardHeight),
      child: Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        // Let SafeArea + Column determine height — no fixed height
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // ── Drag handle ────────────────────────────────────────────────
              Center(
                child: Container(
                  margin: const EdgeInsets.only(top: 12, bottom: 4),
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.grey300,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              // ── Header ────────────────────────────────────────────────────
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 8, 0),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        context.l10n.spareFilters,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'Montserrat',
                          fontSize: 17.sp,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),

              // ── Filter fields — shrink-wrapped, no fixed height ────────────
              Flexible(
                child: SingleChildScrollView(
                  padding: EdgeInsets.fromLTRB(20, 14, 20, bottomPad + 8),
                  child: Obx(() {
                    if (widget.controller.isLoadingFilters.value) {
                      return const _FilterFieldsSkeleton();
                    }
                    final opts = widget.controller.dynamicFilterOptions;
                    if (opts.isEmpty) {
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 24),
                        child: Center(
                          child: Text(
                            context.l10n.spareNoFiltersAvailable,
                            style: TextStyle(
                              fontFamily: 'Montserrat',
                              color: AppColors.grey500,
                            ),
                          ),
                        ),
                      );
                    }
                    return Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ...opts.entries.map((entry) {
                          final key = entry.key;
                          final def =
                              entry.value as Map<String, dynamic>? ?? {};
                          final source = def['source']?.toString();
                          final staticOptions =
                              def['options'] as List<dynamic>?;

                          return Padding(
                            padding: const EdgeInsets.only(bottom: 20),
                            child: _FilterField(
                              filterKey: key,
                              source: source,
                              staticOptions: staticOptions,
                              selectedLabel: _labels[key],
                              selectedValue: _values[key],
                              controller: widget.controller,
                              onSelected: _select,
                              onCleared: _clear,
                            ),
                          );
                        }),
                        // ── Reset + Apply: same size as the Insurance / Finance buttons ──
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            GradientButton.outlined(
                              text: context.l10n.spareReset,
                              onPressed: _resetAndApply,
                              width: 140.w,
                              height: 36.h,
                              fontSize: 14.sp,
                            ),
                            SizedBox(width: 12.w),
                            GradientButton.filled(
                              text: context.l10n.applyFilters,
                              onPressed: _apply,
                              width: 140.w,
                              height: 36.h,
                              fontSize: 14.sp,
                            ),
                          ],
                        ),
                      ],
                    );
                  }),
                ),
              ),
            ],
          ),
        ),
      ), // Container
    ); // Padding
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Skeleton while the filter definitions load — mirrors [_FilterField] rows
// (input boxes with floating labels, 20 apart) and the Apply button.
// ─────────────────────────────────────────────────────────────────────────────

class _FilterFieldsSkeleton extends StatelessWidget {
  const _FilterFieldsSkeleton();

  static const _rows = 4;

  @override
  Widget build(BuildContext context) {
    return AppShimmer(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < _rows; i++)
            const Padding(
              padding: EdgeInsets.only(bottom: 20),
              child: SkeletonBox(
                width: double.infinity,
                height: 40,
                radius: 10,
              ),
            ),
          // Reset + Apply buttons
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SkeletonBox(width: 140.w, height: 36.h, radius: 18),
              SizedBox(width: 12.w),
              SkeletonBox(width: 140.w, height: 36.h, radius: 18),
            ],
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Individual filter field widget
// ─────────────────────────────────────────────────────────────────────────────

/// Field height used across forms (Insurance, Finance), so the filters look the same.
double get _fieldHeight => 40.h;

class _FilterField extends StatelessWidget {
  final String filterKey;
  final String? source;
  final List<dynamic>? staticOptions;
  final String? selectedLabel;
  final String? selectedValue;
  final BuyVehicleController controller;
  final void Function(String key, String label, String value) onSelected;
  final void Function(String key) onCleared;

  const _FilterField({
    required this.filterKey,
    required this.source,
    required this.staticOptions,
    required this.selectedLabel,
    required this.selectedValue,
    required this.controller,
    required this.onSelected,
    required this.onCleared,
  });

  /// The field's own floating label names the filter; Brand and State clear with the × inside
  /// their box, and Reset clears everything.
  @override
  Widget build(BuildContext context) => _field(context);

  Widget _field(BuildContext context) {
    if (filterKey == 'Brand' && source == 'master') {
      return _BrandField(
        label: filterKey,
        controller: controller,
        selected: selectedLabel,
        onSelected: (l, v) => onSelected(filterKey, l, v),
        onCleared: () => onCleared(filterKey),
      );
    }
    if (filterKey == 'State' && source == 'master') {
      return _StateField(
        label: filterKey,
        controller: controller,
        selected: selectedLabel,
        onSelected: (l, v) => onSelected(filterKey, l, v),
        onCleared: () => onCleared(filterKey),
      );
    }
    if (staticOptions != null && staticOptions!.isNotEmpty) {
      return _StaticField(
        label: filterKey,
        hint: context.l10n.spareSelectFilter(filterKey),
        selected: selectedValue,
        options: staticOptions!.map((o) {
          if (o is Map<String, dynamic>) {
            return _Opt(
              o['value']?.toString() ?? '',
              o['label']?.toString() ?? o['value']?.toString() ?? '',
            );
          }
          return _Opt(o.toString(), o.toString());
        }).toList(),
        onSelected: (opt) => onSelected(filterKey, opt.label, opt.value),
      );
    }
    return SizedBox(
      height: _fieldHeight,
      child: TextField(
        onChanged: (v) => onSelected(filterKey, v, v),
        style: TextStyle(fontFamily: 'Montserrat', fontSize: 14.sp),
        decoration: InputDecoration(
          labelText: filterKey,
          hintText: context.l10n.spareEnterFilter(filterKey),
          hintStyle: TextStyle(
            fontFamily: 'Montserrat',
            fontSize: 14.sp,
            color: AppColors.grey400,
          ),
          filled: true,
          fillColor: AppColors.grey50,
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 8,
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: AppColors.grey300),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: AppColors.grey300),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Brand autocomplete (master source)
// ─────────────────────────────────────────────────────────────────────────────

class _BrandField extends StatefulWidget {
  final String label;
  final BuyVehicleController controller;
  final String? selected;
  final void Function(String label, String value) onSelected;
  final VoidCallback onCleared;
  const _BrandField({
    required this.label,
    required this.controller,
    required this.selected,
    required this.onSelected,
    required this.onCleared,
  });

  @override
  State<_BrandField> createState() => _BrandFieldState();
}

class _BrandFieldState extends State<_BrandField> {
  late final TextEditingController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: widget.selected ?? '');
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Obx(
      () => CustomAutocompleteField<_Opt>(
        controller: _ctrl,
        label: widget.label,
        height: _fieldHeight,
        options: widget.controller.brands
            .map((b) => _Opt(b.brandCode, b.brandName))
            .toList(),
        placeholder: widget.controller.isLoadingFilters.value
            ? context.l10n.loading
            : context.l10n.spareSearchBrand,
        prefixIcon: Icons.branding_watermark_outlined,
        isLoading: widget.controller.isLoadingFilters.value,
        displayStringForOption: (o) => o.label,
        forceSelection: true,
        maxDropdownHeight: 200,
        onSelected: (o) => o == null
            ? widget.onCleared()
            : widget.onSelected(o.label, o.value),
        onChanged: (_) {},
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// State autocomplete (master source)
// ─────────────────────────────────────────────────────────────────────────────

class _StateField extends StatefulWidget {
  final String label;
  final BuyVehicleController controller;
  final String? selected;
  final void Function(String label, String value) onSelected;
  final VoidCallback onCleared;
  const _StateField({
    required this.label,
    required this.controller,
    required this.selected,
    required this.onSelected,
    required this.onCleared,
  });

  @override
  State<_StateField> createState() => _StateFieldState();
}

class _StateFieldState extends State<_StateField> {
  late final TextEditingController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: widget.selected ?? '');
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Obx(
      () => CustomAutocompleteField<_Opt>(
        controller: _ctrl,
        label: widget.label,
        height: _fieldHeight,
        options: widget.controller.filterStates
            .map((s) => _Opt(s['state_id'] ?? '', s['state_name'] ?? ''))
            .toList(),
        placeholder: widget.controller.isLoadingFilterStates.value
            ? context.l10n.loading
            : context.l10n.spareSearchState,
        prefixIcon: Icons.location_on_outlined,
        isLoading: widget.controller.isLoadingFilterStates.value,
        displayStringForOption: (o) => o.label,
        forceSelection: true,
        maxDropdownHeight: 200,
        onSelected: (o) => o == null
            ? widget.onCleared()
            : widget.onSelected(o.label, o.value),
        onChanged: (_) {},
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Static dropdown using InlineDropdownField
// ─────────────────────────────────────────────────────────────────────────────

class _StaticField extends StatelessWidget {
  final String label;
  final String hint;
  final String? selected;
  final List<_Opt> options;
  final void Function(_Opt) onSelected;
  const _StaticField({
    required this.label,
    required this.hint,
    required this.selected,
    required this.options,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    final sel = selected == null
        ? null
        : options.firstWhereOrNull((o) => o.value == selected);
    return InlineDropdownField<_Opt>(
      value: sel,
      items: options,
      label: label,
      placeholder: hint,
      itemLabel: (o) => o.label,
      height: _fieldHeight,
      onChanged: (o) {
        if (o != null) onSelected(o);
      },
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Simple option model
// ─────────────────────────────────────────────────────────────────────────────

class _Opt {
  final String value;
  final String label;
  const _Opt(this.value, this.label);
}

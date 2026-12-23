import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/constants/app_colors.dart';
import '../data/repositories/buy_sell_repository_impl.dart';
import '../../../core/design_system/design_system.dart';
import '../../../core/design_system/templates/app_layout.dart';
import '../../../core/design_system/tokens/app_radius.dart';
import '../../../core/design_system/tokens/app_spacing.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/services/share_service.dart';
import '../../../routes/app_routes.dart';
import '../../subscription/models/user_subscription.dart';
import '../../revvot/revvot_buying_power_button.dart';
import '../../revvot/revvot_service.dart';
import '../../app_tour/screen_tour.dart';
import '../controllers/vehicle_detail_controller.dart';
import '../domain/entities/buy_vehicle_entity.dart';
import '../domain/entities/vehicle_files.dart';
import '../../vehicle_reports/vehicle_report_flow.dart';

class BuyVehicleDetailsView extends StatefulWidget {
  /// When true the screen is opened by the vehicle's owner (from My Vehicles):
  /// same layout, but no buyer actions (interest / owner contact / offer /
  /// inspection / wishlist), and registration + chassis are always shown.
  final bool ownerMode;

  const BuyVehicleDetailsView({super.key, this.ownerMode = false});

  @override
  State<BuyVehicleDetailsView> createState() => _BuyVehicleDetailsViewState();
}

class _BuyVehicleDetailsViewState extends State<BuyVehicleDetailsView> {
  bool _showOfferField = false;
  final _offerCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    final args = Get.arguments as Map<String, dynamic>? ?? {};
    final vehicle = args['vehicle'] as BuyVehicleEntity?;
    final vehicleId =
        vehicle?.sbVehicleId ?? args['sb_vehicle_id'] as String? ?? '';
    final categoryCode =
        vehicle?.categoryCode ?? args['category_code'] as String? ?? '';
    if (vehicleId.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        // Ensure controller exists — may be missing on deep-link cold start
        if (!Get.isRegistered<BuyVehicleController>()) {
          Get.put(
            BuyVehicleController(repository: BuySellRepositoryImpl()),
            permanent: false,
          );
        }
        final ctrl = Get.find<BuyVehicleController>();
        // Skip fetch if we already have fresh data for this vehicle.
        if (ctrl.currentVehicleDetail.value?.sbVehicleId == vehicleId &&
            !ctrl.isLoadingDetail.value) {
          return;
        }
        ctrl.fetchVehicleDetail(vehicleId, categoryCode: categoryCode);
      });
    }
  }

  @override
  void dispose() {
    _offerCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!Get.isRegistered<BuyVehicleController>()) {
      Get.put(
        BuyVehicleController(repository: BuySellRepositoryImpl()),
        permanent: false,
      );
    }
    final ctrl = Get.find<BuyVehicleController>();

    return Obx(() {
      // While loading show a skeleton of the detail page inside the layout
      if (ctrl.isLoadingDetail.value) {
        return AppLayout(
          title: context.l10n.vehicleDetailsTitle,
          subtitle: '',
          showBack: true,
          bodyColor: AppColors.cardBackground,
          body: _VehicleDetailSkeleton(ownerMode: widget.ownerMode),
        );
      }

      // Error state
      if (ctrl.detailError.value.isNotEmpty &&
          ctrl.currentVehicleDetail.value == null) {
        return AppLayout(
          title: context.l10n.vehicleDetailsTitle,
          subtitle: '',
          showBack: true,
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    ctrl.detailError.value,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: 'Montserrat',
                      fontSize: 14.sp,
                      color: AppColors.grey600,
                    ),
                  ),
                  SizedBox(height: 16.h),
                  GradientButton.filled(
                    text: context.l10n.retry,
                    onPressed: () {
                      final args = Get.arguments as Map<String, dynamic>? ?? {};
                      final v = args['vehicle'] as BuyVehicleEntity?;
                      final vehicleId =
                          v?.sbVehicleId ??
                          args['sb_vehicle_id'] as String? ??
                          '';
                      final catCode =
                          v?.categoryCode ??
                          args['category_code'] as String? ??
                          '';
                      if (vehicleId.isNotEmpty) {
                        ctrl.fetchVehicleDetail(
                          vehicleId,
                          categoryCode: catCode,
                        );
                      }
                    },
                  ),
                ],
              ),
            ),
          ),
        );
      }

      final vehicle = ctrl.currentVehicleDetail.value;
      if (vehicle == null) {
        return AppLayout(
          title: context.l10n.vehicleDetailsTitle,
          subtitle: '',
          showBack: true,
          bodyColor: AppColors.cardBackground,
          body: _VehicleDetailSkeleton(ownerMode: widget.ownerMode),
        );
      }

      return _buildDetail(context, vehicle, ctrl);
    });
  }

  Widget _buildDetail(
    BuildContext context,
    BuyVehicleEntity vehicle,
    BuyVehicleController ctrl,
  ) {
    final title = '${vehicle.brandName ?? ''} ${vehicle.model ?? ''}'.trim();
    final vehicleName = title.isEmpty ? vehicle.categoryName : title;

    return AppLayout(
      title: vehicleName,
      subtitle: vehicle.sbVehicleId.isNotEmpty ? vehicle.sbVehicleId : '',
      showBack: true,
      bodyColor: AppColors.cardBackground,
      body: _withTour(
        Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.md,
                AppSpacing.md,
                AppSpacing.sm,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // ── Image carousel ───────────────────────────────────────
                  ClipRRect(
                    borderRadius: AppRadius.borderRadiusMd,
                    child: Stack(
                      children: [
                        // Photos, then (with the Vehicle Details Access
                        // plan) RC / insurance images, each labelled.
                        NetworkImageCarousel(
                          imageUrls: [
                            ...vehicle.allImageUrls,
                            for (final d in vehicle.galleryDocuments) d.url,
                          ],
                          captions: [
                            for (final _ in vehicle.allImageUrls) null,
                            ..._DocumentsRow.labels(
                              vehicle.galleryDocuments,
                              rc: context.l10n.rcCopy,
                              insurance: context.l10n.insuranceCopy,
                            ),
                          ],
                          height: 180.h,
                        ),
                        // Category badge top-left
                        Positioned(
                          top: 10,
                          left: 10,
                          child: Container(
                            padding: EdgeInsets.symmetric(
                              horizontal: 10.w,
                              vertical: 5.h,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.primary,
                              borderRadius: BorderRadius.circular(20.r),
                            ),
                            child: Text(
                              vehicle.categoryName.toUpperCase(),
                              style: TextStyle(
                                fontFamily: 'Montserrat',
                                fontSize: 9.sp,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                                letterSpacing: 1.2,
                              ),
                            ),
                          ),
                        ),
                        // Status / wishlist / share — stacked top-right
                        Positioned(
                          top: 10,
                          right: 10,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              if (vehicle.status != null)
                                _StatusBadge(status: vehicle.status!),
                              if (!widget.ownerMode) ...[
                                SizedBox(height: 8.h),
                                Obx(
                                  () => WishlistButton(
                                    isWishlisted: ctrl.isWishlisted(
                                      vehicle.sbVehicleId,
                                    ),
                                    onTap: () => ctrl.toggleWishlist(vehicle),
                                  ),
                                ),
                              ],
                              SizedBox(height: 8.h),
                              TourAnchor(
                                id: 'bs_detail_share',
                                child: _ShareButton(
                                onTap: () async {
                                  if (Get.isRegistered<ShareService>()) {
                                    await ShareService.to.shareVehicle(
                                      sbVehicleId: vehicle.sbVehicleId,
                                      brandName: vehicle.brandName,
                                      modelName: vehicle.model,
                                      year: vehicle.year,
                                      categoryName: vehicle.categoryName,
                                      imageUrl: vehicle.allImageUrls.isNotEmpty
                                          ? vehicle.allImageUrls.first
                                          : null,
                                    );
                                  }
                                },
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(height: 8.h),

                  // ── Price + model year ───────────────────────────────────
                  TourAnchor(
                    id: 'bs_detail_price',
                    child: _PriceHeader(
                      vehicle: vehicle,
                      ownerMode: widget.ownerMode,
                    ),
                  ),
                  SizedBox(height: 6.h),

                  // ── Compact info tiles (2 per row) ───────────────────────
                  TourAnchor(
                    id: 'bs_detail_specs',
                    child: _InfoGrid(
                    tiles: [
                      _InfoTileData(
                        Icons.fingerprint_rounded,
                        context.l10n.vehicle_id,
                        vehicle.sbVehicleId,
                      ),
                      _InfoTileData(
                        Icons.calendar_month_rounded,
                        context.l10n.modelYear,
                        vehicle.year ?? context.l10n.na,
                      ),
                      if (vehicle.hasVehicleDetailsAccess ||
                          widget.ownerMode) ...[
                        _InfoTileData(
                          Icons.badge_outlined,
                          context.l10n.regNumber,
                          vehicle.registrationNumber?.isNotEmpty == true
                              ? vehicle.registrationNumber!
                              : context.l10n.na,
                        ),
                        _InfoTileData(
                          Icons.settings_outlined,
                          context.l10n.chassis_no,
                          vehicle.chassisNumber?.isNotEmpty == true
                              ? vehicle.chassisNumber!
                              : context.l10n.na,
                        ),
                      ],
                      _InfoTileData(
                        Icons.location_on_outlined,
                        context.l10n.location,
                        [vehicle.city, vehicle.state]
                                .where((e) => e != null && e.isNotEmpty)
                                .join(', ')
                                .isEmpty
                            ? context.l10n.na
                            : [vehicle.city, vehicle.state]
                                  .where((e) => e != null && e.isNotEmpty)
                                  .join(', '),
                        fullWidth: true,
                      ),
                    ],
                    ),
                  ),
                  SizedBox(height: 10.h),

                  // ── RC / insurance PDFs ──────────────────────────────────
                  // Image documents are in the gallery above; PDFs can't be
                  // shown there, so they open from these buttons. The backend
                  // sends documents only with the Vehicle Details Access plan
                  // or to the seller, so nothing shows for everyone else.
                  if (vehicle.pdfDocuments.isNotEmpty) ...[
                    _DocumentsRow(documents: vehicle.pdfDocuments),
                    SizedBox(height: 10.h),
                  ],

                  // ── Vehicle details accordion ────────────────────────────
                  _VehicleDetailsAccordion(vehicle: vehicle),
                  SizedBox(height: 8.h),

                  // Buyer actions — hidden for the owner
                  if (!widget.ownerMode) ...[
                    // ── Actions label ────────────────────────────────────────
                    _SectionLabel(
                      icon: Icons.bolt_rounded,
                      title: context.l10n.actions,
                    ),
                    SizedBox(height: 8.h),

                    // ── Get RC / challan / valuation (needs the reg. number,
                    //    which the API sends only with vehicle-details access) ──
                    if (vehicle.registrationNumber?.trim() case final number?
                        when number.isNotEmpty) ...[
                      _ActionCard(
                        gradient: const LinearGradient(
                          colors: [
                            AppColors.ctaGradientStart,
                            AppColors.ctaGradientEnd,
                          ],
                        ),
                        icon: Icons.badge_outlined,
                        title: context.l10n.vrGetRcDetails,
                        subtitle: context.l10n.vrBoxSubtitle,
                        buttonText: context.l10n.vrViewReport,
                        buttonColor: Colors.white,
                        buttonTextColor: AppColors.primary,
                        onTap: () => VehicleReportFlow.start(
                          context,
                          vehicleNumber: number,
                          source: VehicleReportSource.buySell,
                          sourceRef: vehicle.sbVehicleId,
                        ),
                      ),
                      SizedBox(height: 8.h),
                    ],

                    // ── Action card 1: Show Interest ──────────────────────────
                    _ActionCard(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF0F9B8E), Color(0xFF16C79A)],
                      ),
                      icon: Icons.favorite_rounded,
                      title: context.l10n.letUsKnow,
                      subtitle: context.l10n.youreInterested,
                      buttonText: context.l10n.interested,
                      buttonColor: Colors.white,
                      buttonTextColor: const Color(0xFF0F9B8E),
                      onTap: () {
                        final c = Get.find<BuyVehicleController>();
                        c.submitInterest(vehicle);
                      },
                    ),
                    SizedBox(height: 8.h),

                    // ── Action card 2: Become a Member / Connect with Owner ──
                    TourAnchor(
                      id: 'bs_detail_contact',
                      child: _ConnectWithOwnerCard(vehicle: vehicle),
                    ),
                    SizedBox(height: 8.h),

                    // ── Action card 3: Make Offer (expands inline) ──────────
                    TourAnchor(
                      id: 'bs_detail_offer',
                      child: _OfferCard(
                      offerCtrl: _offerCtrl,
                      expanded: _showOfferField,
                      onToggle: () => setState(() {
                        _showOfferField = !_showOfferField;
                        if (!_showOfferField) _offerCtrl.clear();
                      }),
                      onSubmit: () async {
                        final amount = int.tryParse(
                          _offerCtrl.text.replaceAll(',', '').trim(),
                        );
                        if (amount == null || amount <= 0) {
                          Get.snackbar(
                            context.l10n.invalidAmount,
                            context.l10n.pleaseEnterValidOfferAmount,
                            snackPosition: SnackPosition.TOP,
                          );
                          return;
                        }
                        // Client-side 60% validation
                        if (vehicle.price != null && vehicle.price! > 0) {
                          final minRequired = (vehicle.price! * 0.6).ceil();
                          if (amount < minRequired) {
                            Get.snackbar(
                              context.l10n.offerTooLow,
                              context.l10n.minimumOfferPercent(
                                _fmt(minRequired),
                              ),
                              snackPosition: SnackPosition.TOP,
                              backgroundColor: Colors.red.shade700,
                              colorText: Colors.white,
                              duration: const Duration(seconds: 4),
                            );
                            return;
                          }
                        }
                        final c = Get.find<BuyVehicleController>();
                        final error = await c.submitOffer(vehicle, amount);
                        if (error == null) {
                          setState(() {
                            _showOfferField = false;
                            _offerCtrl.clear();
                          });
                          CustomSnackbar.show(
                            message: context.l10n.offerSent,
                            type: SnackbarType.success,
                          );
                        } else {
                          Get.snackbar(
                            context.l10n.offerFailed,
                            error,
                            snackPosition: SnackPosition.TOP,
                            backgroundColor: Colors.red.shade700,
                            colorText: Colors.white,
                          );
                        }
                      },
                      ),
                    ),
                    SizedBox(height: 16.h),

                    // ── Inspection button ────────────────────────────────────
                    vehicle.isInspectionRequested
                        ? Container(
                            width: double.infinity,
                            constraints: BoxConstraints(minHeight: 52.h),
                            padding: EdgeInsets.symmetric(
                              horizontal: 12.w,
                              vertical: 6.h,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.grey100,
                              borderRadius: BorderRadius.circular(12.r),
                              border: Border.all(color: AppColors.grey300),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.check_circle_rounded,
                                  color: AppColors.success,
                                  size: 18.r,
                                ),
                                SizedBox(width: 8.w),
                                Flexible(
                                  child: Text(
                                    context.l10n.inspectionRequested,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontFamily: 'Montserrat',
                                      fontSize: 14.sp,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.grey600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          )
                        : Center(
                            child: GradientButton.filled(
                              text: context.l10n.apprInspection,
                              width: 140.w,
                              height: 36.h,
                              onPressed: () {
                                Get.find<BuyVehicleController>()
                                    .requestInspection(vehicle);
                              },
                            ),
                          ),
                  ],
                  SizedBox(height: 24.h),
                ],
              ),
            ),
          ),
        ],
        ),
      ),
    );
  }

  /// First-visit buyer tour. Owners viewing their own listing get none, so
  /// they don't use up the buyer tour.
  Widget _withTour(Widget child) {
    if (widget.ownerMode) return child;
    return TourScope(
      tourId: 'buy_detail',
      spots: (context) => [
        TourSpot(
          'bs_detail_price',
          context.l10n.tourBsDetailPriceTitle,
          context.l10n.tourBsDetailPriceBody,
        ),
        TourSpot(
          'bs_detail_share',
          context.l10n.tourBsDetailShareTitle,
          context.l10n.tourBsDetailShareBody,
          padding: 6,
          circle: true,
        ),
        TourSpot(
          'bs_detail_specs',
          context.l10n.tourBsDetailSpecsTitle,
          context.l10n.tourBsDetailSpecsBody,
        ),
        TourSpot(
          'bs_detail_contact',
          context.l10n.tourBsDetailContactTitle,
          context.l10n.tourBsDetailContactBody,
        ),
        TourSpot(
          'bs_detail_offer',
          context.l10n.tourBsDetailOfferTitle,
          context.l10n.tourBsDetailOfferBody,
        ),
      ],
      child: child,
    );
  }

  /// Indian number formatting for display in snackbar messages
  static String _fmt(int n) {
    if (n <= 0) return '0';
    final s = n.toString();
    if (s.length <= 3) return s;
    final last3 = s.substring(s.length - 3);
    final rest = s.substring(0, s.length - 3);
    final buf = StringBuffer();
    int count = 0;
    for (int i = rest.length - 1; i >= 0; i--) {
      if (count > 0 && count % 2 == 0) buf.write(',');
      buf.write(rest[i]);
      count++;
    }
    return '${buf.toString().split('').reversed.join()},$last3';
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Detail skeleton — mirrors [_buildDetail]: image carousel, price, info tiles
// (2 per row + full-width location), details accordion header and, for buyers,
// the Actions label + action cards + inspection button.
// ─────────────────────────────────────────────────────────────────────────────

class _VehicleDetailSkeleton extends StatelessWidget {
  final bool ownerMode;
  const _VehicleDetailSkeleton({this.ownerMode = false});

  Widget _tile() => Container(
    padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 6.h),
    decoration: BoxDecoration(
      color: AppColors.grey50,
      borderRadius: BorderRadius.circular(10.r),
      border: Border.all(color: AppColors.grey200),
    ),
    child: AppShimmer(
      child: Row(
        children: [
          SkeletonBox(width: 18.r, height: 18.r, radius: 4),
          SizedBox(width: 8.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                SkeletonBox(width: 50.w, height: 10.h, radius: 4),
                SizedBox(height: 3.h),
                SkeletonBox(width: 80.w, height: 13.h, radius: 4),
              ],
            ),
          ),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      physics: const NeverScrollableScrollPhysics(),
      padding: EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.sm,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Image carousel + price
          AppShimmer(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: AppRadius.borderRadiusMd,
                  child: SkeletonBox(
                    width: double.infinity,
                    height: 180.h,
                    radius: 0,
                  ),
                ),
                SizedBox(height: 8.h),
                SkeletonBox(width: 130.w, height: 24.h),
              ],
            ),
          ),
          SizedBox(height: 6.h),
          // Info tiles: Vehicle ID | Model year, then full-width location
          Row(
            children: [
              Expanded(child: _tile()),
              SizedBox(width: 6.w),
              Expanded(child: _tile()),
            ],
          ),
          SizedBox(height: 6.h),
          _tile(),
          SizedBox(height: 10.h),
          // Vehicle details accordion (collapsed header)
          Container(
            padding: EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: 10.h,
            ),
            decoration: BoxDecoration(
              color: AppColors.white,
              borderRadius: AppRadius.borderRadiusMd,
              border: Border.all(color: AppColors.grey200),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x0A000000),
                  blurRadius: 8,
                  offset: Offset(0, 2),
                ),
              ],
            ),
            child: AppShimmer(
              child: Row(
                children: [
                  SkeletonBox(width: 18.r, height: 18.r, radius: 4),
                  SizedBox(width: 8.w),
                  SkeletonBox(width: 120.w, height: 14.h),
                  const Spacer(),
                  SkeletonBox(width: 22.r, height: 22.r, radius: 6),
                ],
              ),
            ),
          ),
          if (!ownerMode) ...[
            SizedBox(height: 8.h),
            AppShimmer(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Actions label
                  Row(
                    children: [
                      SkeletonBox(width: 3.w, height: 22.h, radius: 2),
                      SizedBox(width: 10.w),
                      SkeletonBox(width: 18.r, height: 18.r, radius: 4),
                      SizedBox(width: 8.w),
                      SkeletonBox(width: 80.w, height: 16.h),
                    ],
                  ),
                  SizedBox(height: 8.h),
                  // Interest / connect with owner / make offer cards
                  for (var i = 0; i < 3; i++) ...[
                    SkeletonBox(
                      width: double.infinity,
                      height: 68.h,
                      radius: 16,
                    ),
                    SizedBox(height: 8.h),
                  ],
                  SizedBox(height: 8.h),
                  // Inspection button
                  Center(
                    child: SkeletonBox(width: 140.w, height: 36.h, radius: 18),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Status badge overlay on image
// ─────────────────────────────────────────────────────────────────────────────

class _ShareButton extends StatelessWidget {
  final VoidCallback onTap;
  const _ShareButton({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: context.l10n.spareShareVehicle,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 32.w,
          height: 32.w,
          decoration: BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.10),
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Icon(
            Icons.share_rounded,
            size: 16.r,
            color: AppColors.primary,
          ),
        ),
      ),
    );
  }
}

/// Plain price line.
class _PriceHeader extends StatelessWidget {
  final BuyVehicleEntity vehicle;
  final bool ownerMode;
  const _PriceHeader({required this.vehicle, this.ownerMode = false});

  @override
  Widget build(BuildContext context) {
    final price = Text(
      ownerMode ? vehicle.formattedPrice : vehicle.displayPrice,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontFamily: 'Montserrat',
        fontSize: 20.sp,
        fontWeight: FontWeight.w800,
        color: AppColors.primary,
      ),
    );
    if (ownerMode || !RevvotService.sdkAvailable) return price;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        price,
        SizedBox(height: 10.h),
        RevvotBuyingPowerButton(externalRef: vehicle.sbVehicleId),
      ],
    );
  }
}

class _InfoTileData {
  final IconData icon;
  final String label;
  final String value;
  final bool fullWidth;
  const _InfoTileData(
    this.icon,
    this.label,
    this.value, {
    this.fullWidth = false,
  });
}

/// Two-per-row grid of compact horizontal tiles (icon | label + value).
class _InfoGrid extends StatelessWidget {
  final List<_InfoTileData> tiles;
  const _InfoGrid({required this.tiles});

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    var i = 0;
    while (i < tiles.length) {
      if (rows.isNotEmpty) rows.add(SizedBox(height: 6.h));
      final t = tiles[i];
      final next = i + 1 < tiles.length ? tiles[i + 1] : null;
      if (t.fullWidth || next == null || next.fullWidth) {
        rows.add(_InfoTile(data: t));
        i += 1;
      } else {
        rows.add(
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: _InfoTile(data: t)),
                SizedBox(width: 6.w),
                Expanded(child: _InfoTile(data: next)),
              ],
            ),
          ),
        );
        i += 2;
      }
    }
    return Column(children: rows);
  }
}

class _InfoTile extends StatelessWidget {
  final _InfoTileData data;
  const _InfoTile({required this.data});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 6.h),
      decoration: BoxDecoration(
        color: AppColors.grey50,
        borderRadius: BorderRadius.circular(10.r),
        border: Border.all(color: AppColors.grey200),
      ),
      child: Row(
        children: [
          Icon(data.icon, size: 18.r, color: AppColors.grey600),
          SizedBox(width: 8.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  data.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Plus Jakarta Sans',
                    fontSize: 10.sp,
                    color: AppColors.grey500,
                  ),
                ),
                SizedBox(height: 1.h),
                Text(
                  data.value,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Montserrat',
                    fontSize: 12.sp,
                    fontWeight: FontWeight.w600,
                    color: AppColors.black,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  final String status;
  const _StatusBadge({required this.status});

  @override
  Widget build(BuildContext context) {
    final isActive = status.toLowerCase() == 'active';
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 5.h),
      decoration: BoxDecoration(
        color: isActive
            ? AppColors.success.withValues(alpha: 0.9)
            : Colors.grey.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(20.r),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6.w,
            height: 6.w,
            decoration: const BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
            ),
          ),
          SizedBox(width: 5.w),
          Text(
            status.toUpperCase(),
            style: TextStyle(
              fontFamily: 'Montserrat',
              fontSize: 9.sp,
              fontWeight: FontWeight.w600,
              color: Colors.white,
              letterSpacing: 0.8,
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Info box — matches auction detail _InfoBox exactly
// ─────────────────────────────────────────────────────────────────────────────

class _InfoBox extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  const _InfoBox({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.fromLTRB(16.r, 12.r, 12.r, 16.r),
      decoration: BoxDecoration(
        color: AppColors.grey50,
        borderRadius: BorderRadius.circular(8.r),
        border: Border.all(color: AppColors.grey200),
      ),
      child: Column(
        children: [
          Icon(icon, size: 20.r, color: AppColors.grey600),
          SizedBox(height: 4.h),
          Text(
            label,
            style: TextStyle(
              fontFamily: 'Plus Jakarta Sans',
              fontSize: 10.sp,
              color: AppColors.grey500,
            ),
            textAlign: TextAlign.center,
          ),
          SizedBox(height: 2.h),
          Text(
            value,
            style: TextStyle(
              fontFamily: 'Montserrat',
              fontSize: 12.sp,
              fontWeight: FontWeight.w600,
              color: AppColors.black,
            ),
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Key Specs card — horizontal grid of spec chips
// ─────────────────────────────────────────────────────────────────────────────

class _KeySpecsCard extends StatelessWidget {
  final BuyVehicleEntity vehicle;
  const _KeySpecsCard({required this.vehicle});

  @override
  Widget build(BuildContext context) {
    final specs = <_SpecItem>[];
    if (vehicle.year != null)
      specs.add(
        _SpecItem(
          Icons.calendar_month_rounded,
          context.l10n.year,
          vehicle.year!,
        ),
      );
    if (vehicle.fuelType != null)
      specs.add(
        _SpecItem(
          Icons.local_gas_station_outlined,
          context.l10n.fuelType,
          vehicle.fuelType!,
        ),
      );
    if (vehicle.bodyType != null)
      specs.add(
        _SpecItem(
          Icons.view_in_ar_outlined,
          context.l10n.bodyType,
          vehicle.bodyType!,
        ),
      );
    if (vehicle.tonnage != null)
      specs.add(
        _SpecItem(
          Icons.fitness_center_outlined,
          context.l10n.tonnage,
          vehicle.tonnage!,
        ),
      );
    if (vehicle.noOfTyresLabel != null)
      specs.add(
        _SpecItem(
          Icons.radio_button_unchecked_rounded,
          context.l10n.noOfTyres,
          vehicle.noOfTyresLabel!,
        ),
      );
    if (vehicle.kv != null)
      specs.add(
        _SpecItem(Icons.bolt_rounded, context.l10n.kvRating, vehicle.kv!),
      );

    if (specs.isEmpty) return const SizedBox.shrink();

    return Container(
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: AppRadius.borderRadiusMd,
        border: Border.all(color: AppColors.grey200),
        boxShadow: [
          BoxShadow(
            color: const Color(0x0A000000),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Padding(
            padding: EdgeInsets.fromLTRB(
              AppSpacing.md,
              14.h,
              AppSpacing.md,
              10.h,
            ),
            child: Row(
              children: [
                Icon(
                  Icons.speed_outlined,
                  size: 18.r,
                  color: AppColors.primary,
                ),
                SizedBox(width: 8.w),
                Expanded(
                  child: Text(
                    context.l10n.keySpecifications,
                    style: TextStyle(
                      fontFamily: 'Montserrat',
                      fontSize: 14.sp,
                      fontWeight: FontWeight.w600,
                      color: AppColors.black,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Divider(height: 1, thickness: 1, color: AppColors.grey100),
          // Spec chips grid
          Padding(
            padding: EdgeInsets.all(AppSpacing.sm),
            child: Wrap(
              spacing: 8.w,
              runSpacing: 8.h,
              children: specs
                  .map(
                    (s) => Container(
                      padding: EdgeInsets.symmetric(
                        horizontal: 12.w,
                        vertical: 8.h,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.grey50,
                        borderRadius: BorderRadius.circular(10.r),
                        border: Border.all(color: AppColors.grey200),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(s.icon, size: 14.r, color: AppColors.primary),
                          SizedBox(width: 6.w),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                s.label,
                                style: TextStyle(
                                  fontFamily: 'Plus Jakarta Sans',
                                  fontSize: 9.sp,
                                  color: AppColors.grey500,
                                ),
                              ),
                              Text(
                                s.value,
                                style: TextStyle(
                                  fontFamily: 'Montserrat',
                                  fontSize: 11.sp,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.black,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  )
                  .toList(),
            ),
          ),
        ],
      ),
    );
  }
}

class _SpecItem {
  final IconData icon;
  final String label;
  final String value;
  const _SpecItem(this.icon, this.label, this.value);
}

// ─────────────────────────────────────────────────────────────────────────────
// Vehicle Details Accordion — expandable, matches auction style
// ─────────────────────────────────────────────────────────────────────────────

class _VehicleDetailsAccordion extends StatefulWidget {
  final BuyVehicleEntity vehicle;
  const _VehicleDetailsAccordion({required this.vehicle});

  @override
  State<_VehicleDetailsAccordion> createState() =>
      _VehicleDetailsAccordionState();
}

class _VehicleDetailsAccordionState extends State<_VehicleDetailsAccordion> {
  bool _expanded = false; // collapsed by default to keep the screen short

  @override
  Widget build(BuildContext context) {
    final v = widget.vehicle;
    return Container(
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: AppRadius.borderRadiusMd,
        border: Border.all(color: AppColors.grey200),
        boxShadow: [
          BoxShadow(
            color: const Color(0x0A000000),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          // Header tap row
          InkWell(
            onTap: () => setState(() => _expanded = !_expanded),
            child: Container(
              padding: EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: 10.h,
              ),
              color: _expanded
                  ? AppColors.lightOrange.withValues(alpha: 0.18)
                  : AppColors.white,
              child: Row(
                children: [
                  Icon(
                    Icons.directions_car_outlined,
                    size: 18.r,
                    color: AppColors.primary,
                  ),
                  SizedBox(width: 8.w),
                  Expanded(
                    child: Text(
                      context.l10n.vehicleDetailsTitle,
                      style: TextStyle(
                        fontFamily: 'Montserrat',
                        fontSize: 14.sp,
                        fontWeight: FontWeight.w600,
                        color: AppColors.black,
                      ),
                    ),
                  ),
                  AnimatedRotation(
                    turns: _expanded ? 0.5 : 0,
                    duration: const Duration(milliseconds: 250),
                    child: Icon(
                      Icons.keyboard_arrow_down_rounded,
                      size: 22.r,
                      color: AppColors.grey600,
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Expandable content
          AnimatedCrossFade(
            firstChild: const SizedBox.shrink(),
            secondChild: _buildDetails(v),
            crossFadeState: _expanded
                ? CrossFadeState.showSecond
                : CrossFadeState.showFirst,
            duration: const Duration(milliseconds: 280),
          ),
        ],
      ),
    );
  }

  Widget _buildDetails(BuyVehicleEntity v) {
    final l10n = context.l10n;
    String yn(bool b) => b ? l10n.yes : l10n.no;
    final rows = <_DetailRowData>[
      if (v.model != null)
        _DetailRowData(Icons.directions_car_outlined, l10n.model, v.model!),
      if (v.fuelType != null)
        _DetailRowData(
          Icons.local_gas_station_outlined,
          l10n.fuelType,
          v.fuelType!,
        ),
      if (v.bodyType != null)
        _DetailRowData(Icons.view_in_ar_outlined, l10n.bodyType, v.bodyType!),
      if (v.tonnage != null)
        _DetailRowData(Icons.fitness_center_outlined, l10n.tonnage, v.tonnage!),
      if (v.noOfTyresLabel != null)
        _DetailRowData(
          Icons.radio_button_unchecked_rounded,
          l10n.noOfTyres,
          v.noOfTyresLabel!,
        ),
      if (v.kv != null)
        _DetailRowData(
          Icons.electrical_services_outlined,
          l10n.kvRating,
          v.kv!,
        ),
      if (v.odometer != null && v.odometer!.isNotEmpty)
        _DetailRowData(Icons.speed_outlined, l10n.odometer, v.odometer!),
      if (v.fitness != null)
        _DetailRowData(
          Icons.verified_outlined,
          l10n.apprFitnessCertificate,
          yn(v.fitness!),
        ),
      if (v.insurance != null)
        _DetailRowData(Icons.shield_outlined, l10n.insurance, yn(v.insurance!)),
      if (v.originalInvoice != null)
        _DetailRowData(
          Icons.receipt_long_outlined,
          l10n.apprOriginalInvoice,
          yn(v.originalInvoice!),
        ),
      if (v.gstApplicability != null)
        _DetailRowData(
          Icons.percent_rounded,
          l10n.apprGstApplicable,
          yn(v.gstApplicability!),
        ),
    ];

    return Column(
      children: [
        Divider(height: 1, thickness: 1, color: AppColors.grey100),
        ...rows.asMap().entries.map(
          (entry) => _DetailRow(
            icon: entry.value.icon,
            label: entry.value.label,
            value: entry.value.value,
            isLast: entry.key == rows.length - 1,
          ),
        ),
      ],
    );
  }
}

class _DetailRowData {
  final IconData icon;
  final String label;
  final String value;
  const _DetailRowData(this.icon, this.label, this.value);
}

// ─────────────────────────────────────────────────────────────────────────────
// Detail row — matches auction _DetailRow
// ─────────────────────────────────────────────────────────────────────────────

class _DetailRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final bool isLast;
  const _DetailRow({
    required this.icon,
    required this.label,
    required this.value,
    this.isLast = false,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: 7.h,
          ),
          child: Row(
            children: [
              Icon(icon, size: 15.r, color: AppColors.grey500),
              SizedBox(width: 8.w),
              Expanded(
                flex: 2,
                child: Text(
                  label,
                  style: TextStyle(
                    fontFamily: 'Plus Jakarta Sans',
                    fontSize: 12.sp,
                    color: AppColors.grey600,
                  ),
                ),
              ),
              Expanded(
                flex: 3,
                child: Text(
                  value,
                  textAlign: TextAlign.end,
                  style: TextStyle(
                    fontFamily: 'Montserrat',
                    fontSize: 12.sp,
                    fontWeight: FontWeight.w600,
                    color: AppColors.black,
                  ),
                  softWrap: true,
                ),
              ),
            ],
          ),
        ),
        if (!isLast)
          Divider(
            height: 1,
            thickness: 1,
            color: AppColors.grey100,
            indent: AppSpacing.md,
            endIndent: AppSpacing.md,
          ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Section label row
// ─────────────────────────────────────────────────────────────────────────────

class _SectionLabel extends StatelessWidget {
  final IconData icon;
  final String title;
  const _SectionLabel({required this.icon, required this.title});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 3.w,
          height: 22.h,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [AppColors.ctaGradientStart, AppColors.ctaGradientEnd],
            ),
            borderRadius: BorderRadius.circular(2.r),
          ),
        ),
        SizedBox(width: 10.w),
        Icon(icon, size: 18.r, color: AppColors.primary),
        SizedBox(width: 8.w),
        Expanded(
          child: Text(
            title,
            style: TextStyle(
              fontFamily: 'Montserrat',
              fontSize: 16.sp,
              fontWeight: FontWeight.w800,
              color: AppColors.black,
            ),
          ),
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// RC / insurance PDF buttons — image documents are in the gallery instead
// ─────────────────────────────────────────────────────────────────────────────

class _DocumentsRow extends StatelessWidget {
  final List<VehicleDocument> documents;
  const _DocumentsRow({required this.documents});

  /// "RC Copy", "Insurance Copy" — numbered ("RC Copy 2") when there are
  /// several of the same kind.
  static List<String> labels(
    List<VehicleDocument> documents, {
    required String rc,
    required String insurance,
  }) {
    final totals = <String, int>{};
    for (final d in documents) {
      totals[d.type] = (totals[d.type] ?? 0) + 1;
    }
    final seen = <String, int>{};
    return [
      for (final d in documents)
        () {
          final n = seen[d.type] = (seen[d.type] ?? 0) + 1;
          final base = d.isRc
              ? rc
              : d.isInsurance
              ? insurance
              : d.type.toUpperCase();
          return (totals[d.type] ?? 1) > 1 ? '$base $n' : base;
        }(),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final names = labels(
      documents,
      rc: context.l10n.rcCopy,
      insurance: context.l10n.insuranceCopy,
    );
    return Wrap(
      spacing: 8.w,
      runSpacing: 8.h,
      children: [
        for (var i = 0; i < documents.length; i++)
          OutlinedButton.icon(
            onPressed: () => launchUrl(
              Uri.parse(documents[i].url),
              mode: LaunchMode.externalApplication,
            ),
            icon: Icon(
              Icons.description_outlined,
              size: 16.r,
              color: AppColors.primary,
            ),
            label: Text(
              names[i],
              style: TextStyle(
                fontFamily: 'Montserrat',
                fontSize: 12.sp,
                fontWeight: FontWeight.w700,
                color: AppColors.primary,
              ),
            ),
            style: OutlinedButton.styleFrom(
              side: const BorderSide(color: AppColors.primary),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20.r),
              ),
              padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 6.h),
            ),
          ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Action card — preserved exactly (gradient colored cards)
// ─────────────────────────────────────────────────────────────────────────────

class _ActionCard extends StatelessWidget {
  final LinearGradient gradient;
  final IconData icon;
  final String title;
  final String subtitle;
  final String buttonText;
  final Color buttonColor;
  final Color buttonTextColor;
  final VoidCallback onTap;

  const _ActionCard({
    required this.gradient,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.buttonText,
    required this.buttonColor,
    required this.buttonTextColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: BoxConstraints(minHeight: 68.h),
      decoration: BoxDecoration(
        gradient: gradient,
        borderRadius: BorderRadius.circular(16.r),
        boxShadow: [
          BoxShadow(
            color: gradient.colors.first.withValues(alpha: 0.35),
            blurRadius: 12,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16.r),
          onTap: onTap,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 6.h),
            child: Row(
              children: [
                // Icon
                Container(
                  width: 36.w,
                  height: 36.w,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(12.r),
                  ),
                  child: Icon(icon, color: Colors.white, size: 22.sp),
                ),
                SizedBox(width: 14.w),
                // Text
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          fontFamily: 'Montserrat',
                          fontSize: 13.sp,
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                        ),
                      ),
                      Text(
                        subtitle,
                        style: TextStyle(
                          fontFamily: 'Montserrat',
                          fontSize: 12.sp,
                          fontWeight: FontWeight.w500,
                          color: Colors.white.withValues(alpha: 0.85),
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(width: 8.w),
                // Button
                ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: 120.w),
                  child: GestureDetector(
                    onTap: onTap,
                    child: Container(
                      padding: EdgeInsets.symmetric(
                        horizontal: 18.w,
                        vertical: 9.h,
                      ),
                      decoration: BoxDecoration(
                        color: buttonColor,
                        borderRadius: BorderRadius.circular(24.r),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.15),
                            blurRadius: 6,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Text(
                        buttonText,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'Montserrat',
                          fontSize: 12.sp,
                          fontWeight: FontWeight.w500,
                          color: AppColors.black,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Offer card — orange gradient card that expands to show inline amount field
// ─────────────────────────────────────────────────────────────────────────────

class _OfferCard extends StatelessWidget {
  final TextEditingController offerCtrl;
  final bool expanded;
  final VoidCallback onToggle;
  final Future<void> Function() onSubmit;

  const _OfferCard({
    required this.offerCtrl,
    required this.expanded,
    required this.onToggle,
    required this.onSubmit,
  });

  static const _g1 = Color(0xFFE8882A);
  static const _g2 = Color(0xFFF5A623);

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeInOut,
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [_g1, _g2]),
        borderRadius: BorderRadius.circular(16.r),
        boxShadow: [
          BoxShadow(
            color: _g1.withValues(alpha: 0.35),
            blurRadius: 12,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // ── Header row (always visible) ──────────────────────────────
            InkWell(
              borderRadius: BorderRadius.vertical(
                top: Radius.circular(16.r),
                bottom: expanded ? Radius.zero : Radius.circular(16.r),
              ),
              onTap: onToggle,
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: 18.w, vertical: 0),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: 72.h),
                  child: Row(
                    children: [
                      // Icon box
                      Container(
                        width: 42.w,
                        height: 42.w,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(12.r),
                        ),
                        child: Icon(
                          Icons.local_offer_rounded,
                          color: Colors.white,
                          size: 22.sp,
                        ),
                      ),
                      SizedBox(width: 14.w),
                      // Title / subtitle
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              context.l10n.submitYour,
                              style: TextStyle(
                                fontFamily: 'Montserrat',
                                fontSize: 13.sp,
                                fontWeight: FontWeight.w600,
                                color: Colors.white,
                              ),
                            ),
                            Text(
                              context.l10n.bestVehicleOffer,
                              style: TextStyle(
                                fontFamily: 'Montserrat',
                                fontSize: 12.sp,
                                fontWeight: FontWeight.w500,
                                color: Colors.white.withValues(alpha: 0.85),
                              ),
                            ),
                          ],
                        ),
                      ),
                      SizedBox(width: 8.w),
                      // Toggle pill
                      ConstrainedBox(
                        constraints: BoxConstraints(maxWidth: 110.w),
                        child: Container(
                          padding: EdgeInsets.symmetric(
                            horizontal: 14.w,
                            vertical: 8.h,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(24.r),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.12),
                                blurRadius: 5,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: Text(
                            expanded
                                ? context.l10n.cancel
                                : context.l10n.submit,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: 'Montserrat',
                              fontSize: 12.sp,
                              fontWeight: FontWeight.w500,
                              color: AppColors.black,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // ── Inline offer input (expands below header) ────────────────
            AnimatedCrossFade(
              duration: const Duration(milliseconds: 240),
              crossFadeState: expanded
                  ? CrossFadeState.showSecond
                  : CrossFadeState.showFirst,
              firstChild: const SizedBox.shrink(),
              secondChild: Padding(
                padding: EdgeInsets.fromLTRB(36.w, 0, 14.w, 12.h),
                child: TextField(
                  controller: offerCtrl,
                  keyboardType: TextInputType.number,
                  autofocus: true,
                  style: TextStyle(
                    fontFamily: 'Montserrat',
                    fontSize: 16.sp,
                    fontWeight: FontWeight.w500,
                    color: Colors.white,
                  ),
                  cursorColor: Colors.white,
                  decoration: InputDecoration(
                    hintText: context.l10n.enterAmount,
                    hintStyle: TextStyle(
                      fontFamily: 'Plus Jakarta Sans',
                      fontSize: 14.sp,
                      color: Colors.white.withValues(alpha: 0.6),
                    ),
                    prefixText: '₹  ',
                    prefixStyle: TextStyle(
                      fontFamily: 'Montserrat',
                      fontSize: 18.sp,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                    suffixIcon: GestureDetector(
                      onTap: onSubmit,
                      child: Container(
                        margin: EdgeInsets.all(6.r),
                        width: 38.w,
                        height: 38.w,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(24.r),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.15),
                              blurRadius: 6,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Icon(
                          Icons.arrow_forward_rounded,
                          color: _g1,
                          size: 18.sp,
                        ),
                      ),
                    ),
                    filled: true,
                    fillColor: Colors.white.withValues(alpha: 0.18),
                    isDense: true,
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 24.w,
                      vertical: 6.h,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(48.r),
                      borderSide: BorderSide(
                        color: Colors.white.withValues(alpha: 0.4),
                      ),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(48.r),
                      borderSide: BorderSide(
                        color: Colors.white.withValues(alpha: 0.4),
                      ),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(48.r),
                      borderSide: const BorderSide(
                        color: Colors.white,
                        width: 1.5,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Become a Member / Connect with Owner card
//
// State machine (priority order):
//   1. vehicle.hasOwnerAccess == true   → phone already revealed by API
//   2. ownerPhones[vehicleId] != null   → phone fetched after payment
//   3. isFetchingOwnerPhone == true     → payment just happened, fetching
//   4. default                          → show Subscribe button
// ─────────────────────────────────────────────────────────────────────────────

class _ConnectWithOwnerCard extends StatefulWidget {
  final BuyVehicleEntity vehicle;
  const _ConnectWithOwnerCard({required this.vehicle});

  @override
  State<_ConnectWithOwnerCard> createState() => _ConnectWithOwnerCardState();
}

class _ConnectWithOwnerCardState extends State<_ConnectWithOwnerCard> {
  Worker? _worker;

  @override
  void initState() {
    super.initState();
    final ctrl = Get.find<BuyVehicleController>();
    final vehicleId = widget.vehicle.sbVehicleId;

    // Seed immediately if API already granted access on this load.
    if (widget.vehicle.hasOwnerAccess) {
      final phone = widget.vehicle.sellerPhone ?? '';
      if (phone.isNotEmpty) {
        ctrl.ownerPhones[vehicleId] = phone;
      }
    }

    // Watch for future fetchVehicleDetail completions (e.g. after payment).
    // When currentVehicleDetail updates with owner access, seed the phone.
    _worker = ever(ctrl.currentVehicleDetail, (fresh) {
      if (fresh == null) return;
      if (fresh.sbVehicleId != vehicleId) return;
      if (!fresh.hasOwnerAccess) return;
      final phone = fresh.sellerPhone ?? '';
      if (phone.isNotEmpty && !ctrl.ownerPhones.containsKey(vehicleId)) {
        ctrl.ownerPhones[vehicleId] = phone;
      }
    });
  }

  @override
  void dispose() {
    _worker?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = Get.find<BuyVehicleController>();
    final vehicleId = widget.vehicle.sbVehicleId;
    final planCode = widget.vehicle.categoryPlan;

    return Obx(() {
      final cachedPhone = ctrl.ownerPhones[vehicleId];
      final isFetching = ctrl.isLoadingDetail.value;
      final hasPhone = cachedPhone != null && cachedPhone.isNotEmpty;

      return Container(
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF3A0CA3), Color(0xFF7209B7)],
          ),
          borderRadius: BorderRadius.circular(16.r),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF3A0CA3).withValues(alpha: 0.35),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        padding: EdgeInsets.all(AppSpacing.md),
        child: Row(
          children: [
            // ── Icon ─────────────────────────────────────────────────────
            Container(
              width: 48.w,
              height: 48.w,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.15),
                shape: BoxShape.circle,
              ),
              child: Icon(
                isFetching
                    ? Icons.hourglass_empty_rounded
                    : hasPhone
                    ? Icons.phone_rounded
                    : Icons.stars_rounded,
                color: Colors.white,
                size: 22.r,
              ),
            ),
            SizedBox(width: AppSpacing.md),

            // ── Text ─────────────────────────────────────────────────────
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    context.l10n.becomeMember,
                    style: TextStyle(
                      fontFamily: 'Montserrat',
                      fontSize: 14.sp,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
                  SizedBox(height: 3.h),
                  Text(
                    isFetching
                        ? context.l10n.fetchingContact
                        : hasPhone
                        ? cachedPhone
                        : context.l10n.connectWithOwner,
                    style: TextStyle(
                      fontFamily: 'Plus Jakarta Sans',
                      fontSize: hasPhone ? 16.sp : 12.sp,
                      fontWeight: hasPhone ? FontWeight.w600 : FontWeight.w400,
                      color: Colors.white.withValues(alpha: 0.9),
                      letterSpacing: hasPhone ? 1.2 : 0,
                    ),
                  ),
                ],
              ),
            ),

            // ── Action ───────────────────────────────────────────────────
            if (isFetching)
              SizedBox(
                width: 20.w,
                height: 20.w,
                child: const CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              )
            else if (hasPhone)
              // Phone is revealed — show Call button
              GestureDetector(
                onTap: () async {
                  final uri = Uri(scheme: 'tel', path: cachedPhone);
                  if (await canLaunchUrl(uri)) {
                    await launchUrl(uri);
                  } else {
                    CustomSnackbar.show(
                      message: '${context.l10n.owner}: $cachedPhone',
                      type: SnackbarType.success,
                    );
                  }
                },
                child: Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: 14.w,
                    vertical: 8.h,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20.r),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.call_rounded,
                        size: 14.r,
                        color: const Color(0xFF3A0CA3),
                      ),
                      SizedBox(width: 4.w),
                      Text(
                        context.l10n.callButton,
                        style: TextStyle(
                          fontFamily: 'Montserrat',
                          fontSize: 12.sp,
                          fontWeight: FontWeight.w600,
                          color: const Color(0xFF3A0CA3),
                        ),
                      ),
                    ],
                  ),
                ),
              )
            else
              // Not yet revealed — requestOwnerContact uses a credit when the
              // user has one, otherwise opens the right purchase: the owner
              // number (SUBT004 holders) or the Vehicle Details plan first.
              GestureDetector(
                onTap: () {
                  final ctrl = Get.find<BuyVehicleController>();
                  ctrl.requestOwnerContact(widget.vehicle);
                },
                child: Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: 14.w,
                    vertical: 8.h,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20.r),
                  ),
                  child: _OwnerContactPriceLabel(
                    ctrl: Get.find<BuyVehicleController>(),
                  ),
                ),
              ),
          ],
        ),
      );
    });
  }
}


/// "Subscribe" or, for a user who can buy an owner number, ~~₹99~~ ₹9.
class _OwnerContactPriceLabel extends StatelessWidget {
  final BuyVehicleController ctrl;
  const _OwnerContactPriceLabel({required this.ctrl});

  static String _rupees(double value) => value == value.roundToDouble()
      ? '₹${value.toInt()}'
      : '₹${value.toStringAsFixed(2)}';

  @override
  Widget build(BuildContext context) {
    const purple = Color(0xFF7209B7);
    return Obx(() {
      final price = ctrl.ownerContactPrice.value;
      final actual = ctrl.ownerContactActualPrice.value;
      final hasCredit = ctrl.ownerContactCredits.value > 0;
      if (hasCredit || !ctrl.canBuyOwnerContact.value || price <= 0) {
        return Text(
          context.l10n.subscribe,
          style: TextStyle(
            fontFamily: 'Montserrat',
            fontSize: 12.sp,
            fontWeight: FontWeight.w600,
            color: purple,
          ),
        );
      }
      return Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          if (actual > price) ...[
            Text(
              _rupees(actual),
              style: TextStyle(
                fontFamily: 'Montserrat',
                fontSize: 11.sp,
                fontWeight: FontWeight.w500,
                color: Colors.grey.shade500,
                decoration: TextDecoration.lineThrough,
                decorationColor: Colors.grey.shade500,
              ),
            ),
            SizedBox(width: 4.w),
          ],
          Text(
            _rupees(price),
            style: TextStyle(
              fontFamily: 'Montserrat',
              fontSize: 13.sp,
              fontWeight: FontWeight.w700,
              color: purple,
            ),
          ),
        ],
      );
    });
  }
}

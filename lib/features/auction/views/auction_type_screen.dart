import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/design_system/templates/app_layout.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/storage/secure_storage_service.dart';
import '../../../core/storage/storage_keys.dart';
import '../../../routes/app_routes.dart';
import '../../app_tour/screen_tour.dart';
import '../../subscription/models/plan_addon.dart';
import '../../subscription/services/plan_addon_gate.dart';
import '../controllers/auction_controller.dart';

// App-wide CTA gradient — identical to GradientButton
const _kGradient = LinearGradient(
  begin: Alignment.topCenter,
  end: Alignment.bottomCenter,
  colors: [AppColors.ctaGradientStart, AppColors.ctaGradientEnd],
);

class AuctionTypeScreen extends StatelessWidget {
  const AuctionTypeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return AppLayout(
      title: context.l10n.auctionZone,
      subtitle: context.l10n.chooseAnyOne,
      body: TourScope(
        tourId: 'auction_type',
        spots: (context) => [
          TourSpot(
            'aucTypeLive',
            context.l10n.tourAucTypeLiveTitle,
            context.l10n.tourAucTypeLiveBody,
          ),
          TourSpot(
            'aucTypeApproved',
            context.l10n.tourAucTypeApprovedTitle,
            context.l10n.tourAucTypeApprovedBody,
          ),
          TourSpot(
            'aucTypeSalvage',
            context.l10n.tourAucTypeSalvageTitle,
            context.l10n.tourAucTypeSalvageBody,
          ),
        ],
        // The three auction types share the screen height, so all of them show without scrolling on any phone.
        // The bottom padding keeps the last card clear of the bottom nav's raised Home button.
        child: Padding(
          padding: EdgeInsets.fromLTRB(16.w, 8.h, 16.w, 40.h),
          child: Column(
            children: [
              Expanded(
                child: TourAnchor(
                  id: 'aucTypeLive',
                  child: _TypeCard(
                    kind: _AuctionKind.live,
                    imagePath: 'assets/images/png/live_bidding.png',
                    title: AuctionType.label(AuctionType.live),
                    subtitle: context.l10n.liveAuctionSubtitle,
                    badgeLabel: context.l10n.liveBadge,
                    icon: Icons.gavel_rounded,
                  ),
                ),
              ),
              SizedBox(height: 12.h),
              // Approved vehicles: with a plan that includes them or the add-on; locked for anyone else.
              Expanded(
                child: TourAnchor(
                  id: 'aucTypeApproved',
                  child: FutureBuilder<bool>(
                    future: hasModuleAccess(PlanAddonCode.approvedVehicles),
                    builder: (context, snap) => _TypeCard(
                      kind: _AuctionKind.approved,
                      imagePath: 'assets/images/png/goverment_inventory.png',
                      title: context.l10n.approvedVehicles,
                      subtitle: context.l10n.liveAuctionSubtitle,
                      badgeLabel: context.l10n.aucVerified,
                      icon: Icons.verified_rounded,
                      locked: snap.data == false,
                    ),
                  ),
                ),
              ),
              SizedBox(height: 12.h),
              // Insurance salvage auction: with a plan that includes salvage or the salvage add-on.
              Expanded(
                child: TourAnchor(
                  id: 'aucTypeSalvage',
                  child: FutureBuilder<bool>(
                    future: hasModuleAccess(PlanAddonCode.salvageAuction),
                    builder: (context, snap) => _TypeCard(
                      kind: _AuctionKind.salvage,
                      imagePath: 'assets/images/png/salvage_auction.jpg',
                      title: context.l10n.insuranceSalvageAuction,
                      subtitle: context.l10n.salvageAuctionSubtitle,
                      badgeLabel: context.l10n.salvageBadge,
                      icon: Icons.car_crash_rounded,
                      locked: snap.data == false,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

enum _AuctionKind { live, approved, salvage }

class _TypeCard extends StatelessWidget {
  final _AuctionKind kind;
  final String imagePath;
  final String title;
  final String subtitle;
  final String badgeLabel;
  final IconData icon;

  /// Shows a lock over the image (a module the user's plan doesn't include).
  final bool locked;

  const _TypeCard({
    required this.kind,
    required this.imagePath,
    required this.title,
    required this.subtitle,
    required this.badgeLabel,
    required this.icon,
    this.locked = false,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () async {
        switch (kind) {
          case _AuctionKind.live:
            Get.toNamed(AppRoutes.auctionCategory);
          case _AuctionKind.approved:
            if (!await ensureModuleAccess(PlanAddonCode.approvedVehicles)) {
              return;
            }
            final userType =
                await SecureStorageService.to.read(StorageKeys.userType) ?? '';
            if (userType.toUpperCase().trim() == 'VENDOR') {
              Get.toNamed(AppRoutes.approvedVehicleBuySell);
            } else {
              Get.toNamed(AppRoutes.approvedVehicleCategory);
            }
          case _AuctionKind.salvage:
            if (!await ensureModuleAccess(PlanAddonCode.salvageAuction)) return;
            Get.toNamed(AppRoutes.salvageAuctions);
        }
      },
      child: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(20.r),
          border: Border.all(color: AppColors.grey200),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.07),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Image banner: takes whatever height the card has left ──
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.vertical(top: Radius.circular(20.r)),
                child: Stack(
                  children: [
                    Image.asset(
                      imagePath,
                      width: double.infinity,
                      height: double.infinity,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => Container(
                        width: double.infinity,
                        height: double.infinity,
                        color: AppColors.grey100,
                        child: Icon(icon, size: 48.r, color: AppColors.grey400),
                      ),
                    ),
                    if (locked)
                      Positioned.fill(
                        child: Container(
                          key: Key('${kind.name}LockOverlay'),
                          color: Colors.black.withValues(alpha: 0.45),
                          alignment: Alignment.center,
                          child: Container(
                            width: 44.r,
                            height: 44.r,
                            decoration: const BoxDecoration(
                              color: Colors.white,
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              Icons.lock_rounded,
                              size: 22.r,
                              color: AppColors.primary,
                            ),
                          ),
                        ),
                      ),
                    // Badge — theme gradient
                    Positioned(
                      top: 12.h,
                      left: 12.w,
                      child: Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: 10.w,
                          vertical: 5.h,
                        ),
                        decoration: BoxDecoration(
                          gradient: _kGradient,
                          borderRadius: BorderRadius.circular(20.r),
                          boxShadow: [
                            BoxShadow(
                              color: AppColors.ctaGradientStart.withValues(
                                alpha: 0.4,
                              ),
                              blurRadius: 6,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(icon, color: Colors.white, size: 12.r),
                            SizedBox(width: 4.w),
                            Flexible(
                              child: Text(
                                badgeLabel.toUpperCase(),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontFamily: 'Montserrat',
                                  fontWeight: FontWeight.w600,
                                  fontSize: 10.sp,
                                  color: Colors.white,
                                  letterSpacing: 0.6,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // ── Text content (compact, one line each) ───────────
            Padding(
              padding: EdgeInsets.fromLTRB(14.w, 8.h, 12.w, 10.h),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: 'Montserrat',
                            fontWeight: FontWeight.w600,
                            fontSize: 15.sp,
                            color: AppColors.textPrimary,
                            height: 1.2,
                          ),
                        ),
                        SizedBox(height: 2.h),
                        Text(
                          subtitle,
                          style: TextStyle(
                            fontFamily: 'Plus Jakarta Sans',
                            fontWeight: FontWeight.w400,
                            fontSize: 12.sp,
                            color: AppColors.textSecondary,
                            height: 1.3,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  SizedBox(width: 12.w),
                  // Chevron circle — theme gradient
                  Container(
                    width: 34.r,
                    height: 34.r,
                    decoration: BoxDecoration(
                      gradient: _kGradient,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.ctaGradientStart.withValues(
                            alpha: 0.35,
                          ),
                          blurRadius: 8,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: Icon(
                      Icons.chevron_right_rounded,
                      color: Colors.white,
                      size: 22.r,
                    ),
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

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart' hide Response;
import 'package:intl/intl.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/design_system/design_system.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/network/endpoints/api_endpoints.dart';
import '../../../core/network/network_service.dart';
import '../../../routes/app_routes.dart';
import '../../approved_vehicles/services/approved_access_gate.dart';
import '../../payment/controllers/payment_controller.dart';
import '../models/plan_addon.dart';
import '../models/user_subscription.dart';
import '../views/auction_plans_screen.dart';
import 'subscription_guard_service.dart';

// Approved Vehicles and Salvage Auction open with a running auction access plan (SUBT001) that includes them or
// carries them as an add-on. Without one, the module shows locked; tapping it offers:
//   - no running auction plan at all: every auction plan with its add-ons on one screen (auction_plans_screen.dart);
//   - the add-on on the running plan, at its price, when the plan offers it (paid through PayU, ends with the plan);
//   - otherwise the auction access plans that include it or offer it, with the add-on picked at checkout.

/// GET /api/v1/plan-addons/my. Null when the server can't say (older server, no network).
Future<MyPlanAddons?> fetchMyPlanAddons({NetworkService? network}) async {
  try {
    final res = await (network ?? Get.find<NetworkService>()).get(
      ApiEndpoints.planAddonsMy,
    );
    final body = res.data;
    if (body is! Map || body['status'] == 'error') return null;
    final data = body['data'];
    if (data is! Map) return null;
    return MyPlanAddons.fromJson(data.map((k, v) => MapEntry('$k', v)));
  } on DioException catch (e) {
    debugPrint(
      '⚠️ /plan-addons/my failed: ${e.response?.statusCode} ${e.message}',
    );
    return null;
  } catch (e) {
    debugPrint('⚠️ /plan-addons/my failed: $e');
    return null;
  }
}

/// Whether the module is open for the user now (asks the server again on a "no" from the cache).
Future<bool> hasModuleAccess(String addonCode) async {
  if (addonCode == PlanAddonCode.approvedVehicles)
    return hasApprovedVehicleAccess();
  final guard = SubscriptionGuardService.to;
  await guard.ensureLoaded();
  if (guard.hasSalvageAccess) return true;
  await guard.invalidateAndReload();
  return guard.hasSalvageAccess;
}

/// True when the module is open (or the user just bought its add-on); otherwise shows how to get it and returns false.
Future<bool> ensureModuleAccess(String addonCode) async {
  if (await hasModuleAccess(addonCode)) return true;
  final mine = await fetchMyPlanAddons();
  if (mine == null) {
    // An older server without add-ons: approved vehicles still come with the Gold plan.
    if (addonCode == PlanAddonCode.approvedVehicles)
      await showApprovedLockedDialog();
    if (addonCode == PlanAddonCode.salvageAuction)
      await _showInfo(appL10n.addonSalvageUnavailable);
    return false;
  }
  if (mine.hasAccess(addonCode)) {
    // Opened since the cache was read (e.g. an admin gave it): refresh the cache and let them in.
    await SubscriptionGuardService.to.invalidateAndReload();
    return true;
  }
  if (mine.isPending(addonCode)) {
    await _showInfo(appL10n.addonPaymentPending(addonName(addonCode)));
    return false;
  }
  if (mine.plans.isEmpty) {
    // No running auction plan at all: every auction plan with its add-ons, this module ticked.
    return await showAuctionPlans(focus: addonCode) &&
        await hasModuleAccess(addonCode);
  }
  final plan = mine.planToBuyOn(addonCode);
  final choice = await Get.dialog<String>(
    ModuleLockedDialog(addonCode: addonCode, plan: plan),
    barrierDismissible: true,
    barrierColor: Colors.black54,
  );
  if (choice == 'buy' && plan != null) return buyAddonOnPlan(plan, addonCode);
  if (choice == 'both' && plan != null) {
    // One payment for the module tapped and the other add-on the plan sells.
    final ok = await buyAddonsOnPlan(plan, [addonCode, otherAddon(addonCode)]);
    return ok && await hasModuleAccess(addonCode);
  }
  if (choice == 'plans') openPlansWithAddon(addonCode);
  return false;
}

/// Opens the auction access plans that include [addonCode] or offer it, with it ticked at checkout.
void openPlansWithAddon(String addonCode) {
  Get.toNamed(
    AppRoutes.subscription,
    arguments: {
      'subscription_source': SubscriptionTypeCode.auction,
      'title': appL10n.coreChooseSubscriptionPlan,
      'subtitle': appL10n.addonPickPlanSubtitle(addonName(addonCode)),
      'plans_only': true,
      'only_addon': addonCode,
      'preselect_addons': [addonCode],
    },
  );
}

/// Pays for [addonCode] on the running [plan]. True once it is paid and the access cache is refreshed.
Future<bool> buyAddonOnPlan(RunningAuctionPlan plan, String addonCode) async {
  final ok = await buyAddonsOnPlan(plan, [addonCode]);
  return ok && await hasModuleAccess(addonCode);
}

/// Pays for [addonCodes] on the running [plan] in one payment (the plan itself is not bought again).
/// True once it is paid and the access cache is refreshed.
Future<bool> buyAddonsOnPlan(
  RunningAuctionPlan plan,
  List<String> addonCodes,
) async {
  if (addonCodes.isEmpty) return false;
  final pc = Get.put(PaymentController());
  pc.reset();
  var paid = false;
  pc.onSuccess = (data, callback) => paid = true;
  pc.onFailure = (message, callback) {
    CustomSnackbar.show(
      message: appL10n.profSubPaymentFailedMsg(message),
      type: SnackbarType.error,
    );
  };
  final ok = await pc.buyPlanAddons(
    userSubCode: plan.userSubCode,
    addons: addonCodes,
  );
  if (!ok || !paid) return false;
  await SubscriptionGuardService.to.invalidateAndReload();
  CustomSnackbar.show(
    message: addonCodes.length == 1
        ? appL10n.addonAdded(addonName(addonCodes.first))
        : appL10n.addonsAddedCount,
    type: SnackbarType.success,
  );
  return true;
}

/// The other add-on (approved vehicles <-> salvage auction).
String otherAddon(String addonCode) =>
    addonCode == PlanAddonCode.approvedVehicles
    ? PlanAddonCode.salvageAuction
    : PlanAddonCode.approvedVehicles;

String addonName(String addonCode) =>
    addonCode == PlanAddonCode.approvedVehicles
    ? appL10n.approvedVehicles
    : appL10n.salvageAuction;

String formatRupees(num amount) {
  final f = NumberFormat.decimalPattern('en_IN');
  return '₹${f.format(amount % 1 == 0 ? amount.toInt() : amount)}';
}

Future<void> _showInfo(String message) => Get.dialog<void>(
  AlertDialog(
    content: Text(message),
    actions: [TextButton(onPressed: () => Get.back(), child: Text(appL10n.ok))],
  ),
);

/// "Salvage auction is locked": add it to the running plan for its price, or pick a plan that has it.
class ModuleLockedDialog extends StatelessWidget {
  final String addonCode;

  /// The running plan the add-on can be bought on; null = no such plan (pick a plan instead).
  final RunningAuctionPlan? plan;

  const ModuleLockedDialog({super.key, required this.addonCode, this.plan});

  @override
  Widget build(BuildContext context) {
    final name = addonName(addonCode);
    final p = plan;
    final price = p?.addon(addonCode)?.price ?? 0;
    // The running plan also sells the other add-on: offer both in one payment.
    final other = p?.addon(otherAddon(addonCode));
    final both = other != null && other.canBuy
        ? price + (other.price ?? 0)
        : null;
    final until = p?.endDate == null
        ? null
        : DateFormat('d MMM yyyy').format(p!.endDate!);
    final title = context.l10n.addonLockedTitle(name);
    final body = p == null
        ? context.l10n.addonLockedPickPlan(name)
        : until == null
        ? context.l10n.addonLockedBuyOnPlanNoEnd(name, p.planName)
        : context.l10n.addonLockedBuyOnPlan(name, p.planName, until);
    return Dialog(
      backgroundColor: AppColors.white,
      insetPadding: EdgeInsets.symmetric(horizontal: 28.w),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20.r)),
      child: Padding(
        padding: EdgeInsets.fromLTRB(20.w, 24.h, 20.w, 18.h),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 56.r,
              height: 56.r,
              decoration: const BoxDecoration(
                color: AppColors.lightOrangeBackground,
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.lock_rounded,
                size: 28.r,
                color: AppColors.primary,
              ),
            ),
            SizedBox(height: 14.h),
            Text(
              title,
              key: const Key('moduleLockedTitle'),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Montserrat',
                fontSize: 15.sp,
                fontWeight: FontWeight.w700,
                color: AppColors.black,
              ),
            ),
            SizedBox(height: 6.h),
            Text(
              body,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Montserrat',
                fontSize: 12.sp,
                color: AppColors.grey600,
              ),
            ),
            SizedBox(height: 18.h),
            if (p != null) ...[
              KeyedSubtree(
                key: const Key('moduleLockedBuy'),
                child: GradientButton.filled(
                  text: context.l10n.addonAddFor(formatRupees(price)),
                  height: 44.h,
                  onPressed: () => Get.back(result: 'buy'),
                ),
              ),
              if (both != null) ...[
                SizedBox(height: 8.h),
                SizedBox(
                  width: double.infinity,
                  height: 44.h,
                  child: OutlinedButton(
                    key: const Key('moduleLockedBuyBoth'),
                    onPressed: () => Get.back(result: 'both'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.primary,
                      side: const BorderSide(color: AppColors.primary),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(24.r),
                      ),
                    ),
                    child: Text(
                      context.l10n.addonAddBothFor(formatRupees(both)),
                      style: TextStyle(
                        fontFamily: 'Montserrat',
                        fontSize: 14.sp,
                        fontWeight: FontWeight.w600,
                        color: AppColors.primary,
                      ),
                    ),
                  ),
                ),
                SizedBox(height: 4.h),
                Text(
                  context.l10n.addonBothHint(addonName(otherAddon(addonCode))),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'Montserrat',
                    fontSize: 11.sp,
                    color: AppColors.grey600,
                  ),
                ),
              ],
              SizedBox(height: 4.h),
              TextButton(
                onPressed: () => Get.back(result: 'plans'),
                child: Text(
                  context.l10n.addonSeePlans,
                  style: TextStyle(
                    fontFamily: 'Montserrat',
                    fontSize: 13.sp,
                    fontWeight: FontWeight.w600,
                    color: AppColors.primary,
                  ),
                ),
              ),
            ] else
              KeyedSubtree(
                key: const Key('moduleLockedPlans'),
                child: GradientButton.filled(
                  text: context.l10n.addonSeePlans,
                  height: 44.h,
                  onPressed: () => Get.back(result: 'plans'),
                ),
              ),
            TextButton(
              onPressed: () => Get.back(),
              child: Text(
                context.l10n.cancel,
                style: TextStyle(
                  fontFamily: 'Montserrat',
                  fontSize: 13.sp,
                  fontWeight: FontWeight.w600,
                  color: AppColors.grey600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

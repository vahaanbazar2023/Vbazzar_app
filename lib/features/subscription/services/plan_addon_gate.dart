import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart' hide Response;
import 'package:intl/intl.dart';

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
import '../views/plan_addons_screen.dart';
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
  // A running plan: a full-screen page with the plan (valid till) and its add-ons, ticked. The plan that sells
  // the module if there is one, else the first running plan (the page then points to other plans).
  final plan = mine.planToBuyOn(addonCode) ?? mine.plans.first;
  final choice = await showPlanAddons(plan, addonCode);
  switch (choice) {
    case PayPlanAddons(:final addonCodes):
      final ok = await buyAddonsOnPlan(plan, addonCodes);
      return ok && await hasModuleAccess(addonCode);
    case SeeOtherPlans():
      openPlansWithAddon(addonCode);
      return false;
    case null:
      return false;
  }
}

var _addonsPageOpen = false;

/// Opens the add-ons page for [plan] with [focus] first; what the user chose, or null when they went back.
Future<PlanAddonsChoice?> showPlanAddons(
  RunningAuctionPlan plan,
  String focus,
) async {
  // One at a time: a second tap while the page opens does nothing.
  if (_addonsPageOpen) return null;
  _addonsPageOpen = true;
  try {
    return await Get.to<PlanAddonsChoice>(
      () => PlanAddonsScreen(plan: plan, focus: focus),
    );
  } finally {
    _addonsPageOpen = false;
  }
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

/// Pays for [addonCodes] on the running [plan] in one payment (the plan itself is not bought again).
/// True once it is paid and the access cache is refreshed.
Future<bool> buyAddonsOnPlan(
  RunningAuctionPlan plan,
  List<String> addonCodes,
) async {
  if (addonCodes.isEmpty) return false;
  if (!await addonCheckout(plan, addonCodes)) return false;
  await SubscriptionGuardService.to.invalidateAndReload();
  CustomSnackbar.show(
    message: addonCodes.length == 1
        ? appL10n.addonAdded(addonName(addonCodes.first))
        : appL10n.addonsAddedCount,
    type: SnackbarType.success,
  );
  return true;
}

/// Pays for add-ons on a running plan through PayU; true once PayU reports success and the server has recorded it.
/// Tests swap it for a fake gateway: PayU can't run there.
@visibleForTesting
Future<bool> Function(RunningAuctionPlan plan, List<String> addonCodes)
addonCheckout = _payAddonsU;

Future<bool> _payAddonsU(
  RunningAuctionPlan plan,
  List<String> addonCodes,
) async {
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
  pc.onCancelled = () => CustomSnackbar.show(
    message: appL10n.youCancelledPayment,
    type: SnackbarType.warning,
  );
  final ok = await pc.buyPlanAddons(
    userSubCode: plan.userSubCode,
    addons: addonCodes,
  );
  return ok && paid;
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

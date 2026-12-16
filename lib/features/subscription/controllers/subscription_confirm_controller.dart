import 'dart:async';

import 'package:get/get.dart';
import '../../../core/design_system/molecules/custom_snackbar.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/storage/secure_storage_service.dart';
import '../../../core/storage/storage_keys.dart';
import '../../../features/auction/controllers/vehicle_listing_controller.dart';
import '../../../features/auction/controllers/my_bids_wins_controller.dart';
import '../../../features/buy_and_sell/controllers/vehicle_detail_controller.dart';
import '../../../features/payment/controllers/payment_controller.dart';
import '../../../features/spare_and_fms/controllers/spare_and_fms_controller.dart';
import '../../../features/service_support/controllers/service_support_controller.dart';
import '../../../routes/app_routes.dart';
import '../models/plan_addon.dart';
import '../models/subscription_plan.dart';
import '../models/user_subscription.dart';
import '../services/plan_addon_gate.dart';
import '../services/subscription_guard_service.dart';
import '../views/plan_addon_sheet.dart';

class SubscriptionEligibility {
  final double walletBalance;
  final bool hasRedeemableAmount;

  const SubscriptionEligibility({
    required this.walletBalance,
    required this.hasRedeemableAmount,
  });
}

class SubscriptionConfirmController extends GetxController {
  final SubscriptionPlan? planArg;
  final String? sourceArg;

  /// Extra args carried through from the originating screen.
  /// Used by INSPECTION / SUBT003 etc. to retrieve pending_vehicle_id.
  final Map<String, dynamic> extraArgs;

  final isLoading = false.obs;
  final isPaymentInProgress = false.obs;
  final priceDisplay = ''.obs;
  final eligibility = Rxn<SubscriptionEligibility>();
  final isPriceDiscounted = false.obs;

  late final PaymentController _paymentCtrl;
  SubscriptionPlan? _plan;

  SubscriptionConfirmController({
    this.planArg,
    this.sourceArg,
    this.extraArgs = const {},
  });

  @override
  void onInit() {
    super.onInit();
    _paymentCtrl = Get.isRegistered<PaymentController>()
        ? Get.find<PaymentController>()
        : Get.put(PaymentController());

    final args = Get.arguments as Map<String, dynamic>? ?? {};
    _plan = planArg ?? args['plan'] as SubscriptionPlan?;

    if (_plan != null) {
      priceDisplay.value =
          '₹${_plan!.price.toStringAsFixed(_plan!.price % 1 == 0 ? 0 : 2)}';
    }

    _loadEligibility();
  }

  Future<void> _loadEligibility() async {
    isLoading.value = true;
    try {
      await Future.delayed(const Duration(milliseconds: 300));
      eligibility.value = const SubscriptionEligibility(
        walletBalance: 0,
        hasRedeemableAmount: false,
      );
    } finally {
      isLoading.value = false;
    }
  }

  void toggleWallet(bool value) {
    final plan = _plan;
    if (plan == null) return;

    final elig = eligibility.value;
    if (value && elig != null && elig.walletBalance > 0) {
      final discounted = (plan.price - elig.walletBalance).clamp(0, plan.price);
      isPriceDiscounted.value = discounted < plan.price;
      priceDisplay.value =
          '₹${discounted.toStringAsFixed(discounted % 1 == 0 ? 0 : 2)}';
    } else {
      isPriceDiscounted.value = false;
      priceDisplay.value =
          '₹${plan.price.toStringAsFixed(plan.price % 1 == 0 ? 0 : 2)}';
    }
  }

  String get source =>
      sourceArg ??
      (Get.arguments as Map<String, dynamic>? ?? {})['source'] as String? ??
      '';

  /// Returns a merged view of all args: Get.arguments + extraArgs.
  /// extraArgs takes priority (set when navigating from requestInspection etc.)
  Map<String, dynamic> get _allArgs => {
    ...(Get.arguments as Map<String, dynamic>? ?? {}),
    ...extraArgs,
  };

  Future<void> onProceedPayment() async {
    final plan = _plan;
    if (plan == null) {
      CustomSnackbar.show(
        message: appL10n.profSubNoPlanSelected,
        type: SnackbarType.error,
      );
      return;
    }

    final userId = await SecureStorageService.to.read(StorageKeys.userId);
    if (userId == null || userId.isEmpty) {
      CustomSnackbar.show(
        message: appL10n.pleaseLoginToContinue,
        type: SnackbarType.error,
      );
      return;
    }

    // Auction access plan with add-ons on offer (e.g. renewing Gold): offer them, ticking the ones the user has now
    // so a renewal keeps them.
    var addons = const <String>[];
    double? amount;
    if (source == SubscriptionTypeCode.auction && plan.paidAddons.isNotEmpty) {
      final mine = await fetchMyPlanAddons();
      final held = <String>{
        for (final p in mine?.plans ?? const <RunningAuctionPlan>[])
          if (p.planCode == plan.planCode)
            for (final a in p.addons)
              if (a.state == 'active') a.addonCode,
      };
      final picked = await showPlanAddonSheet(
        plan,
        preselect: held,
        queuedAfter: mine?.runningUntil,
      );
      if (picked == null) return; // closed without paying
      addons = picked;
      amount =
          plan.price +
          plan.paidAddons
              .where((a) => picked.contains(a.addonCode))
              .fold<double>(0, (s, a) => s + a.price);
    }

    isPaymentInProgress.value = true;

    _paymentCtrl.onSuccess = (data, callback) async {
      isPaymentInProgress.value = false;
      // Navigate immediately — don't make the user wait on API calls.
      // All refreshes happen in the background after navigation.
      _navigateImmediately(source);
    };

    _paymentCtrl.onFailure = (message, callback) {
      isPaymentInProgress.value = false;
      CustomSnackbar.show(
        message: appL10n.profSubPaymentFailedMsg(message),
        type: SnackbarType.error,
      );
    };

    _paymentCtrl.onCancelled = () {
      isPaymentInProgress.value = false;
    };

    final success = await _paymentCtrl.initiatePayment(
      userId: userId,
      planCode: plan.planCode,
      forPayment: amount,
      addons: addons.isEmpty ? null : addons,
    );

    if (!success && isPaymentInProgress.value) {
      isPaymentInProgress.value = false;
    }
  }

  // ─── Immediate navigation — no waiting ──────────────────────────────────

  /// Pops the subscription stack and navigates instantly.
  /// Background refreshes are kicked off after navigation completes.
  void _navigateImmediately(String src) {
    switch (src) {
      case SubscriptionTypeCode.auction: // SUBT001
        // Pop subscription screens, push Auction Zone.
        Get.until(
          (route) =>
              route.settings.name != AppRoutes.subscription &&
              route.settings.name != AppRoutes.subscriptionConfirm &&
              route.settings.name != AppRoutes.walletPayment,
        );
        Get.toNamed(AppRoutes.auctionType);
        CustomSnackbar.show(
          message: appL10n.profSubAuctionActivatedBrowse,
          type: SnackbarType.success,
        );
        // Refresh guard cache in background — no await needed here.
        SubscriptionGuardService.to.invalidateAndReload();
        break;

      case SubscriptionTypeCode.auctionBidLimit: // SUBT002
        // Check both VehicleListingController (main auction) and MyBidsController
        final hasVehicleCtrl = Get.isRegistered<VehicleListingController>();
        final hasMyBidsCtrl = Get.isRegistered<MyBidsController>();

        if (hasVehicleCtrl || hasMyBidsCtrl) {
          // Pop subscription screens immediately — user is back on vehicle
          // detail/listing screen right away.
          Get.until(
            (route) =>
                route.settings.name != AppRoutes.subscription &&
                route.settings.name != AppRoutes.subscriptionConfirm &&
                route.settings.name != AppRoutes.walletPayment,
          );

          // Run the full refresh + bid revalidation pipeline in the background
          if (hasVehicleCtrl) {
            final ctrl = Get.find<VehicleListingController>();
            _runSUBT002BackgroundFlow(ctrl);
          }
          if (hasMyBidsCtrl) {
            final ctrl = Get.find<MyBidsController>();
            _runMyBidsSUBT002BackgroundFlow(ctrl);
          }
        } else {
          // Fallback: controller was disposed — just clean the stack.
          Get.until(
            (route) =>
                route.settings.name != AppRoutes.subscription &&
                route.settings.name != AppRoutes.subscriptionConfirm &&
                route.settings.name != AppRoutes.walletPayment,
          );
          CustomSnackbar.show(
            message: appL10n.buyingLimitUpdated,
            type: SnackbarType.success,
          );
          SubscriptionGuardService.to.invalidateAndReload();
        }
        break;

      case SubscriptionTypeCode.ownerContact: // SUBT003
        final args003 = _allArgs;
        final vehicleId003 = args003['pending_vehicle_id'] as String?;
        final categoryCode003 = args003['category_code'] as String? ?? '';

        // Pop subscription screens — user is back on the vehicle detail.
        Get.until(
          (route) =>
              route.settings.name != AppRoutes.subscription &&
              route.settings.name != AppRoutes.subscriptionConfirm &&
              route.settings.name != AppRoutes.walletPayment,
        );

        CustomSnackbar.show(
          message: appL10n.profSubContactPackActivated,
          type: SnackbarType.success,
        );

        // Re-fetch the vehicle detail — the fresh response will have
        // owner_details_access: "yes" and owner_mobile populated.
        // The card's Obx updates automatically when the phone arrives.
        if (vehicleId003 != null && Get.isRegistered<BuyVehicleController>()) {
          final ctrl003 = Get.find<BuyVehicleController>();
          ctrl003.unlockOwnerContactAndRefresh(
            vehicleId003,
            categoryCode: categoryCode003,
          );
          // Reload quota so credits update in the UI
          unawaited(ctrl003.fetchAccessStatus());
        }
        SubscriptionGuardService.to.invalidateAndReload();
        break;

      case SubscriptionTypeCode
          .vehicleInspection: // SUBT005 — kept for backward compat
      case 'INSPECTION': // per-category inspection plan
        final args005 = _allArgs;
        final vehicleId005 = args005['pending_vehicle_id'] as String?;

        Get.until(
          (route) =>
              route.settings.name != AppRoutes.subscription &&
              route.settings.name != AppRoutes.subscriptionConfirm &&
              route.settings.name != AppRoutes.walletPayment,
        );

        if (vehicleId005 != null && Get.isRegistered<BuyVehicleController>()) {
          Get.find<BuyVehicleController>().unlockInspectionAndRequest(
            vehicleId005,
          );
        } else {
          CustomSnackbar.show(
            message: appL10n.inspectionSubmitted,
            type: SnackbarType.success,
          );
        }
        SubscriptionGuardService.to.invalidateAndReload();
        break;

      case 'SUBT006': // Shop contact — unlock mobile number
        final args006 = _allArgs;
        final shopId006 = args006['shop_id'] as String?;

        Get.until(
          (route) =>
              route.settings.name != AppRoutes.subscription &&
              route.settings.name != AppRoutes.subscriptionConfirm &&
              route.settings.name != AppRoutes.walletPayment,
        );

        if (shopId006 != null && Get.isRegistered<SpareAndFmsController>()) {
          Get.find<SpareAndFmsController>().unlockShopContactById(shopId006);
        } else {
          CustomSnackbar.show(
            message: appL10n.profSubShopContactUnlocked,
            type: SnackbarType.success,
          );
        }
        break;

      case 'SUBT007': // Mechanic contact — unlock mobile number
        final args007 = _allArgs;
        final mechanicId007 = args007['mechanic_id'] as String?;

        Get.until(
          (route) =>
              route.settings.name != AppRoutes.subscription &&
              route.settings.name != AppRoutes.subscriptionConfirm &&
              route.settings.name != AppRoutes.walletPayment,
        );

        if (mechanicId007 != null &&
            Get.isRegistered<ServiceSupportController>()) {
          Get.find<ServiceSupportController>().unlockMechanicContactById(
            mechanicId007,
          );
        } else {
          CustomSnackbar.show(
            message: appL10n.profSubMechanicContactUnlocked,
            type: SnackbarType.success,
          );
        }
        break;

      case SubscriptionTypeCode.vehicleDetailsAccess: // SUBT004
        final pendingVehicle = _allArgs['pending_vehicle'];

        // Pop all subscription screens.
        Get.until(
          (route) =>
              route.settings.name != AppRoutes.subscription &&
              route.settings.name != AppRoutes.subscriptionConfirm &&
              route.settings.name != AppRoutes.walletPayment,
        );

        // Navigate to the vehicle detail the user originally wanted.
        if (pendingVehicle != null) {
          Get.toNamed(
            AppRoutes.buyVehicleDetail,
            arguments: {'vehicle': pendingVehicle},
          );
        }

        CustomSnackbar.show(
          message: appL10n.profSubVehicleDetailsUnlockedCredits,
          type: SnackbarType.success,
        );
        // Refresh guard cache + quota status in background.
        SubscriptionGuardService.to.invalidateAndReload();
        if (Get.isRegistered<BuyVehicleController>()) {
          unawaited(Get.find<BuyVehicleController>().fetchAccessStatus());
        }
        break;

      default:
        Get.offAllNamed(AppRoutes.mySubscriptions);
        CustomSnackbar.show(
          message: appL10n.profSubActivatedPlanActive,
          type: SnackbarType.success,
        );
        SubscriptionGuardService.to.invalidateAndReload();
        break;
    }
  }

  // ─── SUBT002 background pipeline ────────────────────────────────────────

  /// Runs after navigation:
  ///   1. Refresh subscription guard cache
  ///   2. Silent-refresh vehicle list (updates availableBalance in the UI)
  ///   3. Revalidate the pending bid (Case A: place it / Case B: show error)
  Future<void> _runSUBT002BackgroundFlow(VehicleListingController ctrl) async {
    // 1. Refresh subscription cache
    try {
      await SubscriptionGuardService.to.invalidateAndReload();
    } catch (_) {
      CustomSnackbar.show(
        message: appL10n.couldNotRefreshSubscription,
        type: SnackbarType.error,
      );
      return;
    }

    // 2. Refresh vehicle list so availableBalance is up to date in the UI
    await ctrl.silentRefresh();

    // 3. Revalidate pending bid
    await ctrl.revalidatePendingBid();
  }

  /// Background flow for My Bids SUBT002 revalidation:
  /// 1. Refresh subscription cache
  /// 2. Refresh bids list
  /// 3. Revalidate the pending bid (Case A: place it / Case B: show error)
  Future<void> _runMyBidsSUBT002BackgroundFlow(MyBidsController ctrl) async {
    // 1. Refresh subscription cache
    try {
      await SubscriptionGuardService.to.invalidateAndReload();
    } catch (_) {
      CustomSnackbar.show(
        message: appL10n.couldNotRefreshSubscription,
        type: SnackbarType.error,
      );
      return;
    }

    // 2. Refresh bids list
    await ctrl.refresh();

    // 3. Revalidate pending bid
    await ctrl.revalidatePendingBid();
  }
}

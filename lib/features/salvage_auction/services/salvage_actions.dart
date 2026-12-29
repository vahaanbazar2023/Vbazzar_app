import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/design_system/design_system.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../routes/app_routes.dart';
import '../../auction/widgets/bid_confirm_dialog.dart';
import '../../subscription/models/user_subscription.dart';
import '../models/salvage_models.dart';
import '../views/salvage_auto_bid_dialog.dart';
import '../views/salvage_widgets.dart';
import 'salvage_api.dart';
import 'salvage_feed.dart';

/// What the user can do with a salvage vehicle from any screen. Each one talks to the server and tells the user how it
/// went; a changed bid makes every open salvage list re-read its figures.
class SalvageActions {
  const SalvageActions(this.api);

  final SalvageApi api;

  /// Asks to confirm [amount], then places the bid. True when it was placed.
  Future<bool> placeBid(SalvageVehicle v, int amount) async {
    if (amount < v.nextBid) {
      CustomSnackbar.show(
        message: appL10n.salvBidAtLeast(salvageRupees(v.nextBid)),
        type: SnackbarType.error,
      );
      return false;
    }
    if (!await showBidConfirmDialog(amount)) return false;
    try {
      final r = await api.placeBid(
        auctionId: v.auctionId,
        vehicleId: v.vehicleId,
        amount: amount.toDouble(),
      );
      final message = r.message.isEmpty
          ? appL10n.bidPlacedSuccessfully
          : r.message;
      CustomSnackbar.show(
        message: r.auctionExtended
            ? '$message\n${appL10n.salvAuctionExtended}'
            : message,
        type: r.isHighestBidder ? SnackbarType.success : SnackbarType.warning,
      );
      SalvageFeed.notifyChanged();
      return true;
    } catch (e) {
      showError(e);
      // Refused by a rule (outbid meanwhile, auction over): show the current figures.
      if (e is SalvageApiException) SalvageFeed.notifyChanged();
      return false;
    }
  }

  /// The vehicle with its new wishlist state, or null when it failed.
  Future<SalvageVehicle?> toggleWishlist(SalvageVehicle v) async {
    try {
      return v.copyWith(isWishlisted: await api.toggleWishlist(v.vehicleId));
    } catch (e) {
      showError(e);
      return null;
    }
  }

  /// The vehicle with its new watchlist state, or null when it failed. Leaving the watchlist switches auto-bid off.
  Future<SalvageVehicle?> toggleWatchlist(SalvageVehicle v) async {
    try {
      final r = await api.toggleWatchlist(v.vehicleId);
      return v.copyWith(
        isWatchlisted: r.watchlisted,
        isAutoBidEnabled: r.autoBid,
      );
    } catch (e) {
      showError(e);
      return null;
    }
  }

  /// Switches auto-bid; asks first when switching it on, since it can bid at once.
  Future<void> setAutoBid(
    BuildContext context,
    SalvageVehicle v,
    bool on,
  ) async {
    if (on && !await SalvageAutoBidDialog.show(context, v)) return;
    try {
      final r = await api.setAutoBid(v.vehicleId, on);
      if (r.result.message.isNotEmpty) {
        CustomSnackbar.show(message: r.result.message, type: SnackbarType.info);
      }
      SalvageFeed.notifyChanged();
    } catch (e) {
      showError(e);
    }
  }

  void showError(Object e) {
    if (e is SalvageApiException && e.needsBidLimit) {
      Get.dialog<void>(
        AlertDialog(
          content: Text(e.message),
          actions: [
            TextButton(
              onPressed: () => Get.back(),
              child: Text(appL10n.cancel),
            ),
            TextButton(
              onPressed: () {
                Get.back();
                Get.toNamed(
                  AppRoutes.subscription,
                  arguments: {
                    'subscription_source': SubscriptionTypeCode.auctionBidLimit,
                    'title': appL10n.salvIncreaseBidLimit,
                  },
                );
              },
              child: Text(appL10n.salvIncreaseBidLimit),
            ),
          ],
        ),
      );
      return;
    }
    CustomSnackbar.show(
      message: e is SalvageApiException ? e.message : appL10n.salvLoadFailed,
      type: SnackbarType.error,
    );
  }
}

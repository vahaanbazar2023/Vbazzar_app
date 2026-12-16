import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/design_system/molecules/custom_snackbar.dart';
import '../../core/extensions/context_extensions.dart';
import '../../core/services/guest_session.dart';
import '../payment/controllers/payment_controller.dart';
import 'data/vehicle_report_service.dart';
import 'models/vehicle_report_models.dart';
import 'views/vehicle_report_select_sheet.dart';
import 'views/vehicle_report_view.dart';

/// Where the user started buying from (sent to the backend for reporting).
enum VehicleReportSource {
  auction('auction'),
  buySell('buy_sell'),
  other('other');

  const VehicleReportSource(this.apiKey);
  final String apiKey;
}

/// Get RC / challan / valuation for a vehicle:
/// prices -> tick reports -> one PayU payment -> report screen.
/// Reports already bought open straight away.
class VehicleReportFlow {
  VehicleReportFlow._();

  static bool _busy = false;

  static Future<void> start(
    BuildContext context, {
    required String vehicleNumber,
    VehicleReportSource source = VehicleReportSource.other,
    String? sourceRef,
    Set<VehicleReportType>? preselect,
  }) async {
    if (_busy) return;
    if (!GuestSession.requireSignIn()) return;
    final l10n = context.l10n;
    final vn = normalizeVehicleNumber(vehicleNumber);
    if (!isValidVehicleNumber(vn)) {
      CustomSnackbar.show(
        message: l10n.vrInvalidNumber,
        type: SnackbarType.error,
      );
      return;
    }
    // Guards only a double tap before the (modal) spinner is up; it must never
    // stay set while a sheet or PayU is open, or the box would stop responding.
    _busy = true;
    final service = VehicleReportService();
    final VehicleReportStatus? status;
    try {
      status = await _withLoader(() => service.status(vn));
    } finally {
      _busy = false;
    }
    if (status == null || !context.mounted) return;
    final choice = await VehicleReportSelectSheet.show(
      context,
      status: status,
      preselect: preselect,
    );
    if (choice == null || !context.mounted) return;

    if (choice.viewOnly != null) {
      _openReports(vn, status.purchasedTypes, choice.viewOnly!);
      return;
    }
    final types = choice.buy.toList();
    final checkout = await _withLoader(
      () => service.purchase(
        vehicleNumber: vn,
        types: types,
        source: source.apiKey,
        sourceRef: sourceRef,
      ),
    );
    if (checkout == null) return;
    if (checkout.alreadyPurchased || checkout.payment == null) {
      _openReports(
        vn,
        {...status.purchasedTypes, ...types}.toList(),
        types.first,
      );
      return;
    }

    final payment = Get.isRegistered<PaymentController>()
        ? Get.find<PaymentController>()
        : Get.put(PaymentController());
    payment.onSuccess = null;
    payment.onFailure = null;
    payment.onCancelled = null;
    final paid = await payment.checkoutWithPaymentData(
      checkout.payment!,
      planCode: checkout.planCode,
    );
    if (!paid) {
      if (payment.status.value == PaymentStatus.failed) {
        CustomSnackbar.show(
          message: l10n.vrPaymentFailed,
          type: SnackbarType.error,
        );
      }
      return;
    }
    // The backend unlocks the reports once PayU confirms; the report screen retries a 402 briefly.
    _openReports(
      vn,
      {...status.purchasedTypes, ...types}.toList(),
      types.first,
      justPaid: true,
    );
  }

  static void _openReports(
    String vn,
    List<VehicleReportType> types,
    VehicleReportType initial, {
    bool justPaid = false,
  }) {
    Get.to(
      () => VehicleReportView(
        vehicleNumber: vn,
        types: types,
        initial: initial,
        justPaid: justPaid,
      ),
      transition: Transition.rightToLeft,
    );
  }

  /// Full-screen spinner while [task] runs. Closed through the root navigator
  /// (Get.isDialogOpen is not reliable in this app, which left spinners stuck).
  static Future<T?> _withLoader<T>(Future<T> Function() task) async {
    final ctx = Get.overlayContext ?? Get.context;
    var open = ctx != null;
    NavigatorState? nav;
    if (ctx != null) {
      nav = Navigator.of(ctx, rootNavigator: true);
      showDialog<void>(
        context: ctx,
        useRootNavigator: true,
        barrierDismissible: false,
        builder: (_) => const PopScope(
          canPop: false,
          child: Center(child: CircularProgressIndicator()),
        ),
      ).whenComplete(() => open = false);
    }
    try {
      return await task();
    } on VehicleReportException catch (e) {
      _closeLoader(nav, open);
      open = false;
      CustomSnackbar.show(message: e.message, type: SnackbarType.error);
      return null;
    } catch (_) {
      _closeLoader(nav, open);
      open = false;
      CustomSnackbar.show(
        message: appL10n.vrSomethingWrong,
        type: SnackbarType.error,
      );
      return null;
    } finally {
      _closeLoader(nav, open);
    }
  }

  static void _closeLoader(NavigatorState? nav, bool open) {
    if (open && nav != null && nav.mounted) nav.pop();
  }
}

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:payu_checkoutpro_flutter/payu_checkoutpro_flutter.dart';
import 'package:payu_checkoutpro_flutter/PayUConstantKeys.dart';
import '../../auth/services/profile_gate.dart';
import '../config/payu_config.dart';
import '../models/payment_models.dart';
import '../services/hash_service.dart';
import '../services/payment_service.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/services/guest_session.dart';
import '../../../core/services/meta_events_service.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Payment controller — orchestrates PayU SDK checkout flow
// ─────────────────────────────────────────────────────────────────────────────

enum PaymentStatus { idle, initiating, processing, success, failed, cancelled }

class PaymentController extends GetxController
    implements PayUCheckoutProProtocol {
  PaymentController({@visibleForTesting PaymentService? service})
    : _service = service ?? PaymentService();

  final PaymentService _service;

  // ── Observable state ──────────────────────────────────────────────────────
  final status = PaymentStatus.idle.obs;
  final errorMessage = ''.obs;
  final paymentData = Rxn<PaymentData>();

  /// Plan code of the payment in progress (for the Meta Purchase event).
  String _planCode = '';

  // ── PayU SDK instance ─────────────────────────────────────────────────────
  late PayUCheckoutProFlutter _checkoutPro;

  // ── Completer for awaiting payment result ─────────────────────────────────
  Completer<bool>? _paymentCompleter;

  // ── Callbacks (set by caller before initiating) ───────────────────────────
  void Function(PaymentData data, PaymentStatusCallback callback)? onSuccess;
  void Function(String message, PaymentStatusCallback? callback)? onFailure;
  void Function()? onCancelled;

  @override
  void onInit() {
    super.onInit();
    _checkoutPro = PayUCheckoutProFlutter(this);
  }

  // ─────────────────────────────────────────────────────────────────────────
  // Public API
  // ─────────────────────────────────────────────────────────────────────────

  /// Initiates payment via backend, then opens PayU checkout.
  /// Returns true on success, false on failure/cancel.
  Future<bool> initiatePayment({
    required String userId,
    required String planCode,
    double? fromWallet,
    double? forPayment,
    String? referralCode,
    String? inspectionId,
    String? approvedVehicleId,
    String? purpose,
    List<String>? addons,
  }) async {
    if (!GuestSession.requireSignIn())
      return false; // browsing as guest: ask to sign in
    try {
      status.value = PaymentStatus.initiating;
      errorMessage.value = '';

      _planCode = planCode;
      final req = InitiatePaymentReq(
        userId: userId,
        planCode: planCode,
        fromWallet: fromWallet,
        forPayment: forPayment,
        referralCode: referralCode,
        inspectionId: inspectionId,
        approvedVehicleId: approvedVehicleId,
        purpose: purpose,
        addons: addons,
      );

      final res = await _service.initiatePayment(req);
      return await _checkout(res);
    } catch (e) {
      debugPrint('❌ PAYMENT ERROR: $e');
      status.value = PaymentStatus.failed;
      errorMessage.value = e.toString();
      onFailure?.call(e.toString(), null);
      return false;
    }
  }

  /// Buys add-ons (approved vehicles / salvage auction) on a running auction access plan, then opens PayU.
  /// Returns true on success, false on failure/cancel.
  Future<bool> buyPlanAddons({
    required String userSubCode,
    required List<String> addons,
  }) async {
    if (!GuestSession.requireSignIn()) return false;
    try {
      status.value = PaymentStatus.initiating;
      errorMessage.value = '';
      _planCode = 'ADDON';
      final res = await _service.buyPlanAddons(
        userSubCode: userSubCode,
        addons: addons,
      );
      return await _checkout(res);
    } catch (e) {
      debugPrint('❌ ADD-ON PAYMENT ERROR: $e');
      status.value = PaymentStatus.failed;
      errorMessage.value = e.toString();
      onFailure?.call(e.toString(), null);
      return false;
    }
  }

  /// Opens PayU for a payment the server has started; completes when PayU reports back.
  Future<bool> _checkout(InitiatePaymentRes res) async {
    debugPrint('═══════════════════════════════════════════════════');
    debugPrint('📥 Initiate Payment API Response:');
    debugPrint('═══════════════════════════════════════════════════');
    debugPrint('  Status: ${res.status}');
    debugPrint('  Code: ${res.code}');
    debugPrint('  Message: ${res.message}');
    if (res.data != null) {
      debugPrint('  TxnId: ${res.data!.txnId}');
      debugPrint('  Merchant Key: ${res.data!.merchantKey}');
      final formData = res.data!.payuFormData;
      debugPrint('  ── PayU Form Data ──');
      debugPrint('    key: ${formData.key}');
      debugPrint('    txnId: ${formData.txnId}');
      debugPrint('    amount: ${formData.amount}');
      debugPrint('    productInfo: ${formData.productInfo}');
      debugPrint('    firstname: ${formData.firstname}');
      debugPrint('    email: ${formData.email}');
      debugPrint('    phone: ${formData.phone}');
      debugPrint('    surl: ${formData.surl}');
      debugPrint('    furl: ${formData.furl}');
      debugPrint('    hash: ${formData.hash}');
      debugPrint('    udf1: ${formData.udf1}');
      debugPrint('    udf2: ${formData.udf2}');
      debugPrint('    udf3: ${formData.udf3}');
      debugPrint('    udf4: ${formData.udf4}');
      debugPrint('    udf5: ${formData.udf5}');
    }
    debugPrint('═══════════════════════════════════════════════════');

    if (!res.isSuccess || res.data == null) {
      status.value = PaymentStatus.failed;
      errorMessage.value = res.message;
      debugPrint('❌ Initiate Payment FAILED: ${res.message}');
      onFailure?.call(res.message, null);
      return false;
    }

    return _openCheckout(res.data!);
  }

  /// Opens PayU checkout for a payment another backend endpoint already created
  /// (e.g. `/api/v1/vehicle-lookup/purchase`, which returns the same
  /// payment_id / txn_id / payu_form_data / merchant_key shape).
  /// Success / failure are reported to `/api/v1/payments/*` as usual.
  Future<bool> checkoutWithPaymentData(
    PaymentData data, {
    required String planCode,
  }) async {
    if (!GuestSession.requireSignIn()) return false;
    try {
      errorMessage.value = '';
      _planCode = planCode;
      return await _openCheckout(data);
    } catch (e) {
      debugPrint('❌ PAYMENT ERROR: $e');
      status.value = PaymentStatus.failed;
      errorMessage.value = e.toString();
      onFailure?.call(e.toString(), null);
      return false;
    }
  }

  Future<bool> _openCheckout(PaymentData data) async {
    paymentData.value = data;

    // Configure PayUConfig with API-returned credentials (the add-on route sends the key only in the form)
    final merchantKey = data.merchantKey.isNotEmpty
        ? data.merchantKey
        : data.payuFormData.key;
    PayUConfig.setMerchantKey(merchantKey);

    status.value = PaymentStatus.processing;

    // Build PayU payment params using SDK constant keys (matching working code)
    final payuParams = _buildPayUParams(data);
    final payuConfig = _buildPayUConfig();

    debugPrint('═══════════════════════════════════════════════════');
    debugPrint('📤 PayU Request Parameters:');
    debugPrint('═══════════════════════════════════════════════════');
    payuParams.forEach((key, value) {
      debugPrint('  $key: $value');
    });
    debugPrint('═══════════════════════════════════════════════════');

    _paymentCompleter = Completer<bool>();

    await _checkoutPro.openCheckoutScreen(
      payUPaymentParams: payuParams,
      payUCheckoutProConfig: payuConfig,
    );

    return await _paymentCompleter!.future;
  }

  // ─────────────────────────────────────────────────────────────────────────
  // Build PayU params using SDK constant keys (matches working code)
  // ─────────────────────────────────────────────────────────────────────────

  Map<String, dynamic> _buildPayUParams(PaymentData data) {
    final formData = data.payuFormData;

    // Additional parameters (UDFs)
    final additionalParam = {
      PayUAdditionalParamKeys.udf1: formData.udf1,
      PayUAdditionalParamKeys.udf2: formData.udf2,
      PayUAdditionalParamKeys.udf3: formData.udf3,
      PayUAdditionalParamKeys.udf4: formData.udf4,
      PayUAdditionalParamKeys.udf5: formData.udf5,
    };

    // PayU SDK environment: "0" = Production, "1" = Test
    final environment = PayUConfig.isProduction ? "0" : "1";

    final params = <String, dynamic>{
      PayUPaymentParamKey.key: formData.key,
      PayUPaymentParamKey.amount: formData.amount,
      PayUPaymentParamKey.productInfo: formData.productInfo,
      PayUPaymentParamKey.firstName: formData.firstname,
      PayUPaymentParamKey.email: formData.email,
      PayUPaymentParamKey.phone: formData.phone,
      PayUPaymentParamKey.ios_surl: formData.surl,
      PayUPaymentParamKey.ios_furl: formData.furl,
      PayUPaymentParamKey.android_surl: formData.surl,
      PayUPaymentParamKey.android_furl: formData.furl,
      PayUPaymentParamKey.environment: environment,
      "transactionId": formData.txnId,
      PayUPaymentParamKey.additionalParam: additionalParam,
      PayUPaymentParamKey.enableNativeOTP: true,
    };

    // PayU SDK REQUIRES userCredential to always be present.
    // Omitting it causes "Card can not be stored!, user_credentials is missing!"
    // Format MUST be "merchantKey:userIdentifier" (colon-separated).
    final email = formData.email;
    final phone = formData.phone;
    if (email.isNotEmpty) {
      params[PayUPaymentParamKey.userCredential] = '${formData.key}:$email';
    } else if (phone.isNotEmpty) {
      params[PayUPaymentParamKey.userCredential] = '${formData.key}:$phone';
    } else {
      // Fallback: use merchant key + txnId as unique user credential
      params[PayUPaymentParamKey.userCredential] =
          '${formData.key}:${formData.txnId}';
    }

    debugPrint(
      '🔧 PayU Environment: $environment (${PayUConfig.isProduction ? "PRODUCTION" : "TEST"})',
    );
    debugPrint('🔧 Merchant Key: ${formData.key}');

    return params;
  }

  String _hex(Color c) =>
      '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';

  Map<String, dynamic> _buildPayUConfig() {
    final paymentModesOrder = [
      {"Wallets": "PHONEPE"},
      {"UPI": "TEZ"},
      {"Wallets": ""},
      {"EMI": ""},
      {"NetBanking": ""},
    ];

    final customNotes = [
      {
        "custom_note": appL10n.coreSecurePaymentPoweredByPayU,
        "custom_note_category": [
          PayUPaymentTypeKeys.emi,
          PayUPaymentTypeKeys.card,
        ],
      },
      {
        "custom_note": appL10n.coreChoosePreferredPaymentMethod,
        "custom_note_category": null,
      },
    ];

    return {
      // Brand colours from the app theme so the PayU screen matches the app
      PayUCheckoutProConfigKeys.primaryColor: _hex(AppColors.primary),
      PayUCheckoutProConfigKeys.baseTextColor: _hex(AppColors.textPrimary),
      PayUCheckoutProConfigKeys.secondaryColor: '#FFFFFF',
      PayUCheckoutProConfigKeys.merchantName: 'Vahaan Bazar',
      // Android drawable res/drawable/vahaan_payu_logo.png (shown in the PayU header).
      // Looked up by name, so it must stay listed in android/app/src/main/res/raw/keep.xml:
      // a release build strips it otherwise and PayU crashes the app on open.
      PayUCheckoutProConfigKeys.merchantLogo: 'vahaan_payu_logo',
      PayUCheckoutProConfigKeys.showMerchantLogo: true,
      PayUCheckoutProConfigKeys.showExitConfirmationOnCheckoutScreen: true,
      PayUCheckoutProConfigKeys.showExitConfirmationOnPaymentScreen: true,
      PayUCheckoutProConfigKeys.autoSelectOtp: true,
      PayUCheckoutProConfigKeys.autoApprove: true,
      PayUCheckoutProConfigKeys.merchantSMSPermission: true,
      PayUCheckoutProConfigKeys.showCbToolbar: true,
      PayUCheckoutProConfigKeys.merchantResponseTimeout: 30000,
      PayUCheckoutProConfigKeys.waitingTime: 30000,
      PayUCheckoutProConfigKeys.paymentModesOrder: paymentModesOrder,
      PayUCheckoutProConfigKeys.customNotes: customNotes,
    };
  }

  // ─────────────────────────────────────────────────────────────────────────
  // PayUCheckoutProProtocol callbacks
  // ─────────────────────────────────────────────────────────────────────────

  @override
  void generateHash(Map response) {
    // The backend signs it (POST /payments/payu-hash): the salt stays on the server.
    HashService.generateHash(
      response,
      _service,
    ).then((hashResponse) => _checkoutPro.hashGenerated(hash: hashResponse));
  }

  @override
  void onPaymentSuccess(dynamic response) async {
    status.value = PaymentStatus.success;

    final responseData = _extractResponseData(response);
    final callback = _buildCallback(responseData, 'success');

    // Wait for the backend to record the payment before running onSuccess: that call is what activates the plan or
    // credit, and the success handlers use it straight away (e.g. a paid owner number unlocks the pending vehicle).
    // Without the wait the unlock reached the server first, failed, and left the paid credit for the next vehicle.
    // Capped so a slow server never strands the user on the payment screen.
    await _service
        .reportPaymentSuccess(callback)
        .timeout(
          const Duration(seconds: 15),
          onTimeout: () {
            debugPrint(
              '⚠️ /payments/success still pending after 15s; continuing',
            );
            return InitiatePaymentRes(status: 'pending', code: 0, message: '');
          },
        );
    final paid = paymentData.value;
    if (paid != null) {
      MetaEventsService.to.logPurchase(
        amount: double.tryParse(paid.payuFormData.amount) ?? 0,
        planCode: _planCode,
        orderId: paid.txnId,
      );
    }
    onSuccess?.call(paymentData.value!, callback);
    ProfileGate.onPaymentSuccess();

    if (_paymentCompleter != null && !_paymentCompleter!.isCompleted) {
      _paymentCompleter!.complete(true);
    }
  }

  @override
  void onPaymentFailure(dynamic response) {
    status.value = PaymentStatus.failed;

    final responseData = _extractResponseData(response);
    final callback = _buildCallback(responseData, 'failure');

    errorMessage.value =
        responseData['error_Message'] as String? ?? appL10n.paymentFailed;
    _service.reportPaymentFailure(callback);
    onFailure?.call(errorMessage.value, callback);

    if (_paymentCompleter != null && !_paymentCompleter!.isCompleted) {
      _paymentCompleter!.complete(false);
    }
  }

  @override
  Future<void> onPaymentCancel(Map? response) async {
    status.value = PaymentStatus.cancelled;
    errorMessage.value = appL10n.corePaymentCancelledByUser;
    onCancelled?.call();
    await _reportNotPaid(appL10n.corePaymentCancelledByUser);

    if (_paymentCompleter != null && !_paymentCompleter!.isCompleted) {
      _paymentCompleter!.complete(false);
    }
  }

  /// Tells the server a started payment was not paid (cancelled on the PayU page, or an SDK error), the same way a
  /// failed payment is reported. Otherwise the server keeps what the payment started as pending (e.g. an add-on)
  /// for 30 minutes and the user sees "being confirmed" instead of being able to pay again. The server ignores
  /// this for a payment that already succeeded. Awaited, capped, so the next access check sees it.
  Future<void> _reportNotPaid(String reason) async {
    if ((paymentData.value?.txnId ?? '').isEmpty) return;
    final callback = _buildCallback({'error_Message': reason}, 'failure');
    try {
      await _service
          .reportPaymentFailure(callback)
          .timeout(const Duration(seconds: 8));
    } catch (e) {
      debugPrint('⚠️ Could not report the unpaid payment: $e');
    }
  }

  @override
  Future<void> onError(Map? response) async {
    status.value = PaymentStatus.failed;
    final errorMsg =
        response?['error'] as String? ?? appL10n.coreUnknownPaymentError;
    errorMessage.value = errorMsg;
    debugPrint('❌ PayU onError: $response');
    onFailure?.call(errorMessage.value, null);
    await _reportNotPaid(errorMsg);

    if (_paymentCompleter != null && !_paymentCompleter!.isCompleted) {
      _paymentCompleter!.complete(false);
    }
  }

  // ─────────────────────────────────────────────────────────────────────────
  // Helpers
  // ─────────────────────────────────────────────────────────────────────────

  Map<String, dynamic> _extractResponseData(dynamic response) {
    if (response is Map) {
      return Map<String, dynamic>.from(response);
    }
    if (response is String) {
      final map = <String, dynamic>{};
      for (final pair in response.split('&')) {
        final parts = pair.split('=');
        if (parts.length == 2) {
          map[parts[0]] = Uri.decodeComponent(parts[1]);
        }
      }
      return map;
    }
    return {};
  }

  PaymentStatusCallback _buildCallback(
    Map<String, dynamic> data,
    String paymentStatus,
  ) {
    final formData = paymentData.value?.payuFormData;
    final amount = formData?.amount ?? '0';
    return PaymentStatusCallback(
      key: (data['key'] as String?) ?? PayUConfig.merchantKey,
      txnId: (data['txnid'] as String?) ?? paymentData.value?.txnId ?? '',
      amount: amount,
      productInfo:
          (data['productinfo'] as String?) ?? formData?.productInfo ?? '',
      firstname: (data['firstname'] as String?) ?? formData?.firstname ?? '',
      email: (data['email'] as String?) ?? formData?.email ?? '',
      phone: (data['phone'] as String?) ?? formData?.phone ?? '',
      paymentStatus: paymentStatus,
      hash: (data['hash'] as String?) ?? formData?.hash ?? '',
      mode: (data['mode'] as String?) ?? '',
      bankRef: (data['bankref'] as String?) ?? '',
      pgType: (data['PG_TYPE'] as String?) ?? '',
      bankRefNum: (data['bank_ref_num'] as String?) ?? '',
      mihpayid: (data['mihpayid'] as String?) ?? '',
      udf1: (data['udf1'] as String?) ?? formData?.udf1 ?? '',
      udf2: (data['udf2'] as String?) ?? formData?.udf2 ?? '',
      udf3: (data['udf3'] as String?) ?? formData?.udf3 ?? '',
      udf4: (data['udf4'] as String?) ?? formData?.udf4 ?? '',
      udf5: (data['udf5'] as String?) ?? formData?.udf5 ?? '',
      error: (data['error'] as String?) ?? '',
      errorMessage: (data['error_Message'] as String?) ?? '',
      bankcode: (data['bankcode'] as String?) ?? '',
      bankmessage: (data['bankcode'] as String?) ?? '',
      cardhash: (data['cardhash'] as String?) ?? '',
      cardnum: (data['cardnum'] as String?) ?? '',
      paymentSource: (data['payment_source'] as String?) ?? '',
      payuMoneyId: (data['payuMoneyId'] as String?) ?? '',
      status: (data['status'] as String?) ?? '',
      surl: (data['surl'] as String?) ?? formData?.surl ?? '',
      furl: (data['furl'] as String?) ?? formData?.furl ?? '',
    );
  }

  /// Reset state for reuse
  void reset() {
    status.value = PaymentStatus.idle;
    errorMessage.value = '';
    paymentData.value = null;
    _paymentCompleter = null;
    onSuccess = null;
    onFailure = null;
    onCancelled = null;
  }
}

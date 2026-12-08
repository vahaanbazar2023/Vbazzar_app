import 'dart:async';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/localisation/app_localizations.dart';
import '../../../core/services/logger_service.dart';
import '../../../core/services/meta_events_service.dart';
import '../../../core/services/notification_service.dart';
import '../../../core/services/location_service.dart';
import '../../../core/models/location_models.dart';
import '../../../core/design_system/design_system.dart';
import '../data/auth_data_source.dart';
import '../repositories/auth_repository.dart';
import '../models/otp_response.dart';
import '../models/otp_verify_models.dart';
import '../models/complete_profile_models.dart';
import '../../../core/services/deep_link_service.dart';
import '../../../routes/app_routes.dart';
import '../../language/controllers/language_controller.dart';
import '../../main_shell/controllers/main_shell_controller.dart';
import '../../../core/extensions/context_extensions.dart';

/// Where the referral code typed on the login screen stands.
enum ReferralStatus { idle, checking, valid, invalid, disabled, unavailable }

class AuthController extends GetxController {
  AuthRepository? _authRepository;
  AuthRepository get authRepository => _authRepository ??= AuthRepository();
  @visibleForTesting
  set authRepository(AuthRepository value) => _authRepository = value;

  LocationService get locationService => LocationService.to;

  // ── Text controllers ──────────────────────────────────────────
  final phoneController = TextEditingController();
  final otpController = TextEditingController();

  /// One focus node for the OTP field for the screen's whole life. Made in build(), it was replaced on every rebuild
  /// (the keyboard opening is one), and iOS lost the field it was filling the SMS code into.
  final otpFocusNode = FocusNode();
  final referralController = TextEditingController();

  // Password sign-in and password reset
  final usernameController = TextEditingController();
  final passwordController = TextEditingController();
  final resetCodeController = TextEditingController();
  final newPasswordController = TextEditingController();

  // Complete-profile form controllers
  final firstNameController = TextEditingController();
  final lastNameController = TextEditingController();
  final emailController = TextEditingController();

  // ── Reactive state ────────────────────────────────────────────
  final errorText = Rxn<String>();
  final isLoading = false.obs;
  final phoneText = ''.obs;
  final otpText = ''.obs;
  final transactionId = Rxn<String>();
  final userId = Rxn<String>();
  final isNewUser = false.obs;

  // Referral-code check (GET /share/validate-referral-code, API key only)
  final referralStatus = ReferralStatus.idle.obs;
  final referrerName = Rxn<String>();
  Timer? _referralDebounce;
  int _referralCheckSeq =
      0; // ignore answers that arrive after the text changed
  static const int referralCodeLength = 9; // e.g. VB0000013

  // Complete-profile form state
  final firstNameText = ''.obs;
  final lastNameText = ''.obs;
  final emailText = ''.obs;
  final firstNameErrorText = Rxn<String>();
  final emailErrorText = Rxn<String>();
  final selectedState = Rxn<StateModel>();
  final selectedCity = Rxn<CityModel>();
  final stateErrorText = Rxn<String>();
  final cityErrorText = Rxn<String>();
  final availableStates = <StateModel>[].obs;
  final availableCities = <CityModel>[].obs;
  final isLoadingStates = false.obs;
  final isLoadingCities = false.obs;

  // Login screen: OTP (log in or sign up) or password
  final isPasswordMode = false.obs;
  final usernameText = ''.obs;
  final passwordText = ''.obs;
  final resetCodeText = ''.obs;
  final newPasswordText = ''.obs;
  final resetTransactionId = Rxn<String>();

  // Consent tick-boxes on the OTP form
  final agreedToTerms = false.obs;
  final marketingOptIn = false.obs;

  // OTP timer
  final otpTimer = 120.obs;
  final canResendOtp = false.obs;
  Timer? _timer;

  // ── Computed ──────────────────────────────────────────────────
  bool get isPhoneValid => phoneText.value.trim().length >= 10;

  bool get isPasswordFormValid =>
      usernameText.value.trim().length >= 3 && passwordText.value.isNotEmpty;

  bool get isResetFormValid =>
      resetCodeText.value.trim().length >= 4 &&
      newPasswordText.value.length >= 8;

  bool get isCompleteProfileFormValid =>
      firstNameText.value.trim().length >= 3 &&
      emailText.value.trim().isNotEmpty &&
      selectedState.value != null &&
      selectedCity.value != null &&
      firstNameErrorText.value == null &&
      emailErrorText.value == null &&
      stateErrorText.value == null &&
      cityErrorText.value == null;

  String get formattedTimer {
    final m = (otpTimer.value ~/ 60).toString().padLeft(2, '0');
    final s = (otpTimer.value % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  // ── Listener callbacks ────────────────────────────────────────
  void _phoneListener() {
    try {
      phoneText.value = phoneController.text;
    } catch (_) {}
  }

  void _otpListener() {
    try {
      otpText.value = otpController.text;
    } catch (_) {}
  }

  void _firstNameListener() {
    try {
      firstNameText.value = firstNameController.text;
      _validateFirstName();
    } catch (_) {}
  }

  void _emailListener() {
    try {
      emailText.value = emailController.text;
      _validateEmail();
    } catch (_) {}
  }

  /// Check the code shortly after the user stops typing a full-length code.
  void _referralListener() {
    final code = referralController.text.trim();
    _referralDebounce?.cancel();
    _referralCheckSeq++;
    referrerName.value = null;
    if (code.length < referralCodeLength) {
      referralStatus.value = ReferralStatus.idle;
      return;
    }
    referralStatus.value = ReferralStatus.checking;
    _referralDebounce = Timer(
      const Duration(milliseconds: 400),
      () => validateReferralCode(code),
    );
  }

  /// Ask the backend whether [code] (default: the typed one) can be applied at signup.
  /// A network failure leaves the status `unavailable` and never blocks login: the server
  /// validates the code again when the OTP is verified.
  Future<void> validateReferralCode([String? code]) async {
    final value = (code ?? referralController.text).trim().toUpperCase();
    if (value.isEmpty) {
      referralStatus.value = ReferralStatus.idle;
      return;
    }
    final seq = ++_referralCheckSeq;
    referralStatus.value = ReferralStatus.checking;
    try {
      final result = await authRepository.validateReferralCode(value);
      if (seq != _referralCheckSeq) return;
      referrerName.value = result.valid ? result.referrerFirstName : null;
      referralStatus.value = result.valid
          ? ReferralStatus.valid
          : result.isDisabled
          ? ReferralStatus.disabled
          : ReferralStatus.invalid;
    } catch (e) {
      LoggerService.to.error('validateReferralCode failed: $e');
      if (seq == _referralCheckSeq) {
        referralStatus.value = ReferralStatus.unavailable;
      }
    }
  }

  /// Make sure a typed code has been checked (e.g. the user tapped Send OTP before the debounce fired).
  @visibleForTesting
  Future<void> ensureReferralChecked() async {
    if (referralController.text.trim().isEmpty) return;
    if (referralStatus.value == ReferralStatus.idle ||
        referralStatus.value == ReferralStatus.checking ||
        referralStatus.value == ReferralStatus.unavailable) {
      await validateReferralCode();
    }
  }

  /// False (and tells the user) when a typed referral code is not valid. A code that could not be
  /// checked (offline, server error) or that Refer & Earn is switched off for does not block login.
  Future<bool> _referralAllowsLogin() async {
    await ensureReferralChecked();
    if (referralController.text.trim().isNotEmpty &&
        referralStatus.value == ReferralStatus.invalid) {
      final message = appL10n.referralInvalidCode;
      errorText.value = message;
      CustomSnackbar.show(message: message, type: SnackbarType.error);
      return false;
    }
    return true;
  }

  @override
  void onInit() {
    super.onInit();
    referralController.addListener(_referralListener);
    phoneController.addListener(_phoneListener);
    otpController.addListener(_otpListener);
    firstNameController.addListener(_firstNameListener);
    emailController.addListener(_emailListener);
    usernameController.addListener(_usernameListener);
    passwordController.addListener(_passwordListener);
    resetCodeController.addListener(_resetCodeListener);
    newPasswordController.addListener(_newPasswordListener);
  }

  void _usernameListener() => usernameText.value = usernameController.text;
  void _passwordListener() => passwordText.value = passwordController.text;
  void _resetCodeListener() => resetCodeText.value = resetCodeController.text;
  void _newPasswordListener() =>
      newPasswordText.value = newPasswordController.text;

  @override
  void onClose() {
    _referralDebounce?.cancel();
    referralController.removeListener(_referralListener);
    phoneController.removeListener(_phoneListener);
    otpController.removeListener(_otpListener);
    firstNameController.removeListener(_firstNameListener);
    emailController.removeListener(_emailListener);

    phoneController.dispose();
    otpController.dispose();
    otpFocusNode.dispose();
    referralController.dispose();
    firstNameController.dispose();
    lastNameController.dispose();
    emailController.dispose();
    usernameController.dispose();
    passwordController.dispose();
    resetCodeController.dispose();
    newPasswordController.dispose();
    _timer?.cancel();
    super.onClose();
  }

  // ── Validation helpers ────────────────────────────────────────
  void _validateFirstName() {
    final v = firstNameText.value.trim();
    if (v.isEmpty) {
      firstNameErrorText.value = null;
      return;
    }
    if (v.length < 3) {
      firstNameErrorText.value = appL10n.inspMin3Characters;
      return;
    }
    firstNameErrorText.value = null;
  }

  void _validateEmail() {
    final v = emailText.value.trim();
    if (v.isEmpty) {
      emailErrorText.value = null;
      return;
    }
    final ok = RegExp(
      r'^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$',
    ).hasMatch(v);
    emailErrorText.value = ok ? null : appL10n.inspEnterValidEmail;
  }

  String? validatePhoneNumber(BuildContext context, String? value) {
    final l10n = LanguageController.to.getLocalizations(context);
    if (value == null || value.trim().isEmpty)
      return l10n.pleaseEnterYourPhoneNumber;
    if (value.trim().length < 10) return l10n.pleaseEnterValidPhoneNumber;
    return null;
  }

  void onPhoneChanged(String value) {
    if (errorText.value != null) errorText.value = null;
  }

  // ── OTP timer ─────────────────────────────────────────────────
  void _startOtpTimer() {
    _timer?.cancel();
    otpTimer.value = 120;
    canResendOtp.value = false;
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (otpTimer.value > 0) {
        otpTimer.value--;
      } else {
        canResendOtp.value = true;
        t.cancel();
      }
    });
  }

  // ── Send OTP (/api/v2/auth/login) ─────────────────────────────
  Future<void> sendOtp(BuildContext context) async {
    errorText.value = null;
    isLoading.value = true;

    final phone = phoneController.text.trim();
    final validationError = validatePhoneNumber(context, phone);
    if (validationError != null) {
      errorText.value = validationError;
      isLoading.value = false;
      CustomSnackbar.show(message: validationError, type: SnackbarType.error);
      return;
    }

    if (!agreedToTerms.value) {
      isLoading.value = false;
      CustomSnackbar.show(
        message: appL10n.authAgreeRequired,
        type: SnackbarType.error,
      );
      return;
    }

    if (!await _referralAllowsLogin()) {
      isLoading.value = false;
      return;
    }

    try {
      final fcmToken = NotificationService.instance.fcmToken ?? '';
      LoggerService.to.info('Sending OTP to: $phone');

      final OtpResponse response = await authRepository.sendOtp(
        phone: phone,
        fcmToken: fcmToken,
      );

      if (response.isSuccess && response.data != null) {
        transactionId.value = response.data!.transactionId;
        userId.value = response.data!.userId;
        isNewUser.value = response.data!.isNewUser;
        otpController.clear();
        _startOtpTimer();

        // Referral codes are for new users only: tell an existing user why theirs won't be applied.
        final referralRefused =
            !isNewUser.value && referralController.text.trim().isNotEmpty;
        if (referralRefused) referralController.clear();

        if (Get.currentRoute != AppRoutes.verifyOtp) {
          Get.toNamed(AppRoutes.verifyOtp);
        }
        CustomSnackbar.show(
          message: referralRefused
              ? appL10n.authReferralExistingUser
              : response.message,
          type: referralRefused ? SnackbarType.warning : SnackbarType.success,
        );
      } else {
        errorText.value = response.message;
        CustomSnackbar.show(
          message: response.message,
          type: SnackbarType.error,
        );
      }
    } on NetworkException catch (e) {
      errorText.value = e.toString();
      CustomSnackbar.show(message: e.toString(), type: SnackbarType.error);
    } on ValidationException catch (e) {
      errorText.value = e.toString();
      CustomSnackbar.show(message: e.toString(), type: SnackbarType.error);
    } catch (e) {
      LoggerService.to.error('sendOtp error: $e');
      errorText.value = appL10n.failedToSendOTP;
      CustomSnackbar.show(message: errorText.value!, type: SnackbarType.error);
    } finally {
      isLoading.value = false;
    }
  }

  // ── Resend OTP ────────────────────────────────────────────────
  Future<void> resendOtp() async {
    try {
      isLoading.value = true;
      final phone = phoneController.text.trim();
      if (phone.isEmpty) {
        CustomSnackbar.show(
          message: appL10n.inspPhoneNumberNotFound,
          type: SnackbarType.error,
        );
        return;
      }
      final fcmToken = NotificationService.instance.fcmToken ?? '';
      final OtpResponse response = await authRepository.sendOtp(
        phone: phone,
        fcmToken: fcmToken,
      );
      if (response.isSuccess && response.data != null) {
        transactionId.value = response.data!.transactionId;
        userId.value = response.data!.userId;
        otpController.clear();
        _startOtpTimer();
        CustomSnackbar.show(
          message: response.message.isNotEmpty
              ? response.message
              : appL10n.inspOtpResentSuccessfully,
          type: SnackbarType.success,
        );
      } else {
        CustomSnackbar.show(
          message: response.message.isNotEmpty
              ? response.message
              : appL10n.failedToResendOtp,
          type: SnackbarType.error,
        );
      }
    } on NetworkException catch (e) {
      CustomSnackbar.show(message: e.toString(), type: SnackbarType.error);
    } catch (e) {
      LoggerService.to.error('resendOtp error: $e');
      CustomSnackbar.show(
        message: appL10n.inspFailedToResendOtpTryAgain,
        type: SnackbarType.error,
      );
    } finally {
      isLoading.value = false;
    }
  }

  // ── Verify OTP (/api/v2/auth/verify-otp) ─────────────────────
  Future<void> verifyOtp(BuildContext context, String otp) async {
    final l10n = AppLocalizations.of(context)!;
    errorText.value = null;
    isLoading.value = true;

    try {
      if (!_isValidOtp(otp))
        throw ValidationException(l10n.otpVerificationFailed);
      if (transactionId.value == null || transactionId.value!.isEmpty) {
        throw ValidationException(l10n.transactionIdNotFound);
      }

      final phone = phoneController.text.trim();
      if (phone.isEmpty)
        throw ValidationException(l10n.pleaseEnterYourPhoneNumber);

      final uid = userId.value;
      if (uid == null || uid.isEmpty) {
        throw ValidationException(l10n.inspSessionExpiredRetry);
      }

      final fcmToken = NotificationService.instance.fcmToken;
      LoggerService.to.info(
        'Verifying OTP for transaction: ${transactionId.value}',
      );

      // Pick up any deep-link referral code saved before login
      // The referral input (prefilled from the deep link, editable by the
      // user) takes precedence over the stored code.
      String? pendingRef;
      String? pendingContentType;
      String? pendingContentId;
      if (Get.isRegistered<DeepLinkService>()) {
        pendingRef = DeepLinkService.to.consumePendingReferralCode();
        pendingContentType = DeepLinkService.to.consumePendingContentType();
        pendingContentId = DeepLinkService.to.consumePendingContentId();
      }

      // Referral applies to new users only; don't send it for existing ones.
      final typedRef = referralController.text.trim();
      if (typedRef.isNotEmpty) pendingRef = typedRef;
      if (!isNewUser.value) pendingRef = null;

      final OtpVerifyResponse response = await authRepository.verifyOtp(
        userId: uid,
        phone: phone,
        otpCode: otp,
        transactionId: transactionId.value!,
        fcmToken: fcmToken,
        referralCode: pendingRef,
        contentType: pendingContentType,
        contentId: pendingContentId,
        // An unticked box means "not asked", never a withdrawal or an opt-out.
        termsAccepted: agreedToTerms.value ? true : null,
        marketingOptIn: marketingOptIn.value ? true : null,
      );

      if (response.isSuccess && response.data != null) {
        final data = response.data!;
        LoggerService.to.info(
          'OTP verified. profileCompleted=${data.profileCompleted}',
        );
        _clearTransactionData();

        if (data.isNewUser || isNewUser.value) {
          MetaEventsService.to.logRegistration(method: 'phone_otp');
        } else {
          MetaEventsService.to.logLogin(method: 'phone_otp');
        }

        CustomSnackbar.show(
          message: response.message.isNotEmpty
              ? response.message
              : l10n.otpVerifiedSuccessfully,
          type: SnackbarType.success,
        );

        // Profile is requested after the user's first payment (ProfileGate),
        // not at login.
        _landOnHome();
      } else {
        errorText.value = response.message.isNotEmpty
            ? response.message
            : l10n.otpVerificationFailed;
        CustomSnackbar.show(
          message: errorText.value!,
          type: SnackbarType.error,
        );
      }
    } on ValidationException catch (e) {
      errorText.value = e.message;
      CustomSnackbar.show(message: e.message, type: SnackbarType.error);
    } on AuthException catch (e) {
      errorText.value = e.message;
      CustomSnackbar.show(message: e.message, type: SnackbarType.error);
    } on NetworkException catch (e) {
      errorText.value = e.message;
      CustomSnackbar.show(message: l10n.networkError, type: SnackbarType.error);
    } catch (e, stack) {
      LoggerService.to.error('verifyOtp error', e, stack);
      errorText.value = l10n.otpVerificationFailed;
      CustomSnackbar.show(
        message: l10n.otpVerificationFailed,
        type: SnackbarType.error,
      );
    } finally {
      isLoading.value = false;
    }
  }

  // ── Password sign-in (/api/v1/auth/login) ─────────────────────
  Future<void> loginWithPassword() async {
    final username = usernameController.text.trim();
    final password = passwordController.text;
    if (username.length < 3 || password.isEmpty) {
      CustomSnackbar.show(
        message: appL10n.authEnterUsernameAndPassword,
        type: SnackbarType.error,
      );
      return;
    }

    errorText.value = null;
    isLoading.value = true;
    try {
      final failure = await authRepository.loginWithPassword(
        usernamePhone: username,
        password: password,
        fcmToken: NotificationService.instance.fcmToken,
      );
      if (failure != null) {
        errorText.value = failure;
        CustomSnackbar.show(message: failure, type: SnackbarType.error);
        return;
      }
      passwordController.clear();
      MetaEventsService.to.logLogin(method: 'password');
      _landOnHome();
    } catch (e, stack) {
      LoggerService.to.error('loginWithPassword error', e, stack);
      final msg = _apiErrorMessage(e) ?? appL10n.authLoginFailed;
      errorText.value = msg;
      CustomSnackbar.show(message: msg, type: SnackbarType.error);
    } finally {
      isLoading.value = false;
    }
  }

  // ── Forgot / set password (/api/v1/auth/forgot-password/*) ────
  /// Texts a reset code to the account's mobile number. True when it was sent.
  Future<bool> sendPasswordResetCode() async {
    final username = usernameController.text.trim();
    if (username.length < 6) {
      CustomSnackbar.show(
        message: appL10n.authUsernameOrMobile,
        type: SnackbarType.error,
      );
      return false;
    }

    isLoading.value = true;
    try {
      final response = await authRepository.sendPasswordResetOtp(username);
      final tx = response.data?.transactionId ?? '';
      if (!response.isSuccess || tx.isEmpty) {
        CustomSnackbar.show(
          message: response.message.isNotEmpty
              ? response.message
              : appL10n.authTryAgain,
          type: SnackbarType.error,
        );
        return false;
      }
      resetTransactionId.value = tx;
      resetCodeController.clear();
      newPasswordController.clear();
      _startOtpTimer(); // Resend stays locked for 120 seconds
      CustomSnackbar.show(
        message: response.message,
        type: SnackbarType.success,
      );
      return true;
    } catch (e, stack) {
      LoggerService.to.error('sendPasswordResetCode error', e, stack);
      CustomSnackbar.show(
        message: _apiErrorMessage(e) ?? appL10n.authTryAgain,
        type: SnackbarType.error,
      );
      return false;
    } finally {
      isLoading.value = false;
    }
  }

  /// Sets the new password with the reset code. True when it was changed.
  Future<bool> resetPassword() async {
    final tx = resetTransactionId.value ?? '';
    if (!isResetFormValid || tx.isEmpty) return false;

    isLoading.value = true;
    try {
      final response = await authRepository.resetPassword(
        usernamePhone: usernameController.text.trim(),
        otpCode: resetCodeController.text.trim(),
        transactionId: tx,
        newPassword: newPasswordController.text,
      );
      if (!response.isSuccess) {
        CustomSnackbar.show(
          message: response.message.isNotEmpty
              ? response.message
              : appL10n.authTryAgain,
          type: SnackbarType.error,
        );
        return false;
      }
      resetTransactionId.value = null;
      resetCodeController.clear();
      newPasswordController.clear();
      passwordController.clear();
      CustomSnackbar.show(
        message: appL10n.authPasswordChanged,
        type: SnackbarType.success,
      );
      return true;
    } catch (e, stack) {
      LoggerService.to.error('resetPassword error', e, stack);
      CustomSnackbar.show(
        message: _apiErrorMessage(e) ?? appL10n.authTryAgain,
        type: SnackbarType.error,
      );
      return false;
    } finally {
      isLoading.value = false;
    }
  }

  // ── Complete Profile (/api/v2/auth/complete-profile) ──────────
  Future<void> completeProfile(BuildContext context) async {
    _validateFirstName();
    _validateEmail();
    validateState();
    validateCity();

    if (firstNameText.value.trim().length < 3) {
      firstNameErrorText.value = appL10n.inspMin3Characters;
    }
    if (emailText.value.trim().isEmpty) {
      emailErrorText.value = appL10n.inspEmailRequired;
    }

    if (!isCompleteProfileFormValid) {
      CustomSnackbar.show(
        message: appL10n.inspFillRequiredFields,
        type: SnackbarType.error,
      );
      return;
    }

    isLoading.value = true;
    try {
      // Prefer in-memory value; fall back to secure storage (survives hot reload / controller recreation)
      String uid = userId.value ?? '';
      if (uid.isEmpty) {
        uid = await authRepository.getUserId() ?? '';
      }
      if (uid.isEmpty)
        throw Exception('User session expired. Please login again.');

      final request = CompleteProfileRequest(
        userId: uid,
        firstName: firstNameController.text.trim(),
        lastName: lastNameController.text.trim(),
        email: emailController.text.trim(),
        state: selectedState.value!.stateName,
        city: selectedCity.value!.cityName,
      );

      final response = await authRepository.completeProfile(request);

      if (response.isSuccess) {
        await authRepository.markProfileCompleted();
        LoggerService.to.info('Profile completed for user: $uid');
        CustomSnackbar.show(
          message: response.message.isNotEmpty
              ? response.message
              : appL10n.inspProfileCompleted,
          type: SnackbarType.success,
        );
        Get.offAllNamed(AppRoutes.home);
      } else {
        CustomSnackbar.show(
          message: response.message.isNotEmpty
              ? response.message
              : appL10n.inspFailedToSaveProfile,
          type: SnackbarType.error,
        );
      }
    } catch (e) {
      LoggerService.to.error('completeProfile error: $e');
      final msg =
          _apiErrorMessage(e) ?? appL10n.inspFailedToSaveProfileTryAgain;
      if (msg.toLowerCase().contains('email')) emailErrorText.value = msg;
      CustomSnackbar.show(message: msg, type: SnackbarType.error);
    } finally {
      isLoading.value = false;
    }
  }

  /// After a login, open the app on the Home tab. The shell controller outlives
  /// logout, so it must be reset or the app opens on the tab used last time.
  void _landOnHome() {
    if (Get.isRegistered<MainShellController>()) {
      Get.find<MainShellController>().resetToHome();
    }
    Get.offAllNamed(AppRoutes.home);
  }

  /// Message carried by an API/validation/network exception, if any.
  String? _apiErrorMessage(Object e) {
    try {
      final m = (e as dynamic).message;
      if (m is String && m.trim().isNotEmpty) return m;
    } catch (_) {}
    return null;
  }

  // ── Location helpers ──────────────────────────────────────────
  Future<void> fetchStates() async {
    try {
      isLoadingStates.value = true;
      stateErrorText.value = null;
      final states = await locationService.fetchStates();
      availableStates.value = states;
    } catch (e) {
      stateErrorText.value = appL10n.inspFailedToLoadStates;
      CustomSnackbar.show(
        message: appL10n.inspFailedToLoadStatesTryAgain,
        type: SnackbarType.error,
      );
    } finally {
      isLoadingStates.value = false;
    }
  }

  void onStateSelected(StateModel? state) {
    selectedState.value = state;
    stateErrorText.value = null;
    selectedCity.value = null;
    availableCities.clear();
    cityErrorText.value = null;
    if (state != null) fetchCitiesForState(state.stateId);
  }

  Future<void> fetchCitiesForState(String stateId) async {
    try {
      isLoadingCities.value = true;
      cityErrorText.value = null;
      final cities = await locationService.fetchCities(stateId);
      availableCities.value = cities;
    } catch (e) {
      cityErrorText.value = appL10n.inspFailedToLoadCities;
      CustomSnackbar.show(
        message: appL10n.inspFailedToLoadCitiesTryAgain,
        type: SnackbarType.error,
      );
    } finally {
      isLoadingCities.value = false;
    }
  }

  void onCitySelected(CityModel? city) {
    selectedCity.value = city;
    cityErrorText.value = null;
  }

  bool validateState() {
    if (selectedState.value == null) {
      stateErrorText.value = appL10n.inspPleaseSelectAState;
      return false;
    }
    stateErrorText.value = null;
    return true;
  }

  bool validateCity() {
    if (selectedCity.value == null) {
      cityErrorText.value = appL10n.inspPleaseSelectACity;
      return false;
    }
    cityErrorText.value = null;
    return true;
  }

  // ── Internal helpers ──────────────────────────────────────────
  bool _isValidOtp(String otp) {
    final clean = otp.trim();
    return clean.isNotEmpty &&
        RegExp(r'^\d+$').hasMatch(clean) &&
        clean.length >= 4 &&
        clean.length <= 8;
  }

  /// Prefills the referral input from a stored deep-link code, if the user
  /// hasn't typed one already. Call when the login screen opens or a new
  /// deep link arrives.
  void prefillReferralFromDeepLink() {
    if (referralController.text.trim().isNotEmpty) return;
    if (!Get.isRegistered<DeepLinkService>()) return;
    final code = DeepLinkService.to.peekPendingReferralCode();
    if (code != null && code.isNotEmpty) referralController.text = code;
  }

  void _clearTransactionData() {
    transactionId.value = null;
    otpController.clear();
    referralController.clear();
    referralStatus.value = ReferralStatus.idle;
    referrerName.value = null;
  }
}

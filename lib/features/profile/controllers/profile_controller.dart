import 'dart:async';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../core/services/logger_service.dart';
import '../../../core/services/location_service.dart';
import '../../../core/models/location_models.dart';
import '../../../core/design_system/design_system.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../routes/app_routes.dart';
import '../../../core/services/guest_session.dart';
import '../models/activity_summary.dart';
import '../models/profile_models.dart';
import '../models/wallet_models.dart';
import '../repositories/profile_repository.dart';

class ProfileController extends GetxController {
  final ProfileRepository _repository;

  ProfileController({ProfileRepository? repository})
    : _repository = repository ?? ProfileRepository();

  // ── Profile data ──────────────────────────────────────────────
  final profileData = Rxn<ProfileData>();
  final isLoading = false.obs;
  final isRefreshing = false.obs;

  // ── Activity per module (stats card + explore card) ─────────────
  final activity = Rxn<ActivitySummary>();
  final isLoadingActivity = false.obs;

  // ── Wallet data ──────────────────────────────────────────────
  final walletData = Rxn<WalletDashboardData>();
  final isLoadingWallet = false.obs;

  // ── Manage Profile form ───────────────────────────────────────
  TextEditingController firstNameController = TextEditingController();
  TextEditingController lastNameController = TextEditingController();
  TextEditingController emailController = TextEditingController();
  TextEditingController phoneNumberController = TextEditingController();
  TextEditingController stateTextController = TextEditingController();
  TextEditingController cityTextController = TextEditingController();

  final firstNameText = ''.obs;
  final lastNameText = ''.obs;
  final emailText = ''.obs;
  final phoneNumberText = ''.obs;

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
  final isUpdatingProfile = false.obs;

  LocationService get locationService => LocationService.to;

  bool get isManageProfileFormValid =>
      firstNameText.value.trim().length >= 3 &&
      emailText.value.trim().isNotEmpty &&
      selectedState.value != null &&
      selectedCity.value != null &&
      firstNameErrorText.value == null &&
      emailErrorText.value == null &&
      stateErrorText.value == null &&
      cityErrorText.value == null;

  // ── Lifecycle ─────────────────────────────────────────────────
  @override
  void onInit() {
    super.onInit();
    firstNameController.addListener(_firstNameListener);
    emailController.addListener(_emailListener);
    fetchProfile();
    fetchActivity();
  }

  @override
  void onClose() {
    firstNameController.removeListener(_firstNameListener);
    emailController.removeListener(_emailListener);
    firstNameController.dispose();
    lastNameController.dispose();
    emailController.dispose();
    phoneNumberController.dispose();
    stateTextController.dispose();
    cityTextController.dispose();
    super.onClose();
  }

  // ── Listeners ─────────────────────────────────────────────────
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

  // ── Validation ────────────────────────────────────────────────
  void _validateFirstName() {
    final v = firstNameText.value.trim();
    if (v.isEmpty) {
      firstNameErrorText.value = null;
      return;
    }
    if (v.length < 3) {
      firstNameErrorText.value = appL10n.profMin3Characters;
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
    emailErrorText.value = ok ? null : appL10n.enterValidEmailAddress;
  }

  bool validateState() {
    if (selectedState.value == null) {
      stateErrorText.value = appL10n.profPleaseSelectState;
      return false;
    }
    stateErrorText.value = null;
    return true;
  }

  bool validateCity() {
    if (selectedCity.value == null) {
      cityErrorText.value = appL10n.profPleaseSelectCity;
      return false;
    }
    cityErrorText.value = null;
    return true;
  }

  // ── Fetch profile ─────────────────────────────────────────────
  Future<void> fetchProfile() async {
    if (GuestSession.isGuest) return; // a guest has no profile or wallet
    isLoading.value = true;
    try {
      final response = await _repository.fetchProfile();
      if (response.isSuccess && response.data != null) {
        profileData.value = response.data;
      }
    } catch (e) {
      LoggerService.to.error('fetchProfile error: $e');
    } finally {
      isLoading.value = false;
    }
  }

  /// Loads the stats; on failure the card keeps its last numbers (or shows dashes).
  Future<void> fetchActivity() async {
    if (GuestSession.isGuest) return; // a guest has no profile or wallet
    isLoadingActivity.value = true;
    try {
      final summary = await _repository.fetchActivitySummary();
      if (summary != null) activity.value = summary;
    } catch (e) {
      LoggerService.to.error('fetchActivity error: $e');
    } finally {
      isLoadingActivity.value = false;
    }
  }

  Future<void> refreshProfile() async {
    isRefreshing.value = true;
    fetchActivity();
    try {
      final response = await _repository.fetchProfile();
      if (response.isSuccess && response.data != null) {
        profileData.value = response.data;
      }
    } catch (e) {
      LoggerService.to.error('refreshProfile error: $e');
    } finally {
      isRefreshing.value = false;
    }
  }

  // ── Navigate to Manage Profile ────────────────────────────────
  Future<void> openManageProfile() async {
    Get.toNamed(AppRoutes.manageProfile);
  }

  // ── Initialize manage profile form ────────────────────────────

  /// Synchronously recreates all form TextEditingControllers.
  /// Call this BEFORE building the form widget tree (e.g. in initState)
  /// so widgets never receive a disposed controller instance.
  void recreateFormControllers() {
    try {
      firstNameController.removeListener(_firstNameListener);
      emailController.removeListener(_emailListener);
      firstNameController.dispose();
      lastNameController.dispose();
      emailController.dispose();
      phoneNumberController.dispose();
      stateTextController.dispose();
      cityTextController.dispose();
    } catch (_) {}
    firstNameController = TextEditingController();
    lastNameController = TextEditingController();
    emailController = TextEditingController();
    phoneNumberController = TextEditingController();
    stateTextController = TextEditingController();
    cityTextController = TextEditingController();
    firstNameController.addListener(_firstNameListener);
    emailController.addListener(_emailListener);
  }

  Future<void> initManageProfileForm() async {
    // Fetch states first
    await fetchStates();

    // Pre-fill form from profile data
    final p = profileData.value;
    if (p != null) {
      firstNameController.text = p.firstName;
      lastNameController.text = p.lastName;
      emailController.text = p.email;
      phoneNumberController.text = p.phoneNumber;
      firstNameText.value = p.firstName;
      lastNameText.value = p.lastName;
      emailText.value = p.email;
      phoneNumberText.value = p.phoneNumber;

      // Try to match state
      if (p.state.isNotEmpty) {
        final match = availableStates.firstWhereOrNull(
          (s) => s.stateName.toLowerCase() == p.state.toLowerCase(),
        );
        if (match != null) {
          selectedState.value = match;
          stateTextController.text = match.stateName;
          await fetchCitiesForState(match.stateId);
          // Try to match city
          if (p.city.isNotEmpty) {
            final cityMatch = availableCities.firstWhereOrNull(
              (c) => c.cityName.toLowerCase() == p.city.toLowerCase(),
            );
            if (cityMatch != null) {
              selectedCity.value = cityMatch;
              cityTextController.text = cityMatch.cityName;
            }
          }
        }
      }
    }
  }

  // ── Location helpers ──────────────────────────────────────────
  Future<void> fetchStates() async {
    try {
      isLoadingStates.value = true;
      stateErrorText.value = null;
      final states = await locationService.fetchStates();
      availableStates.value = states;
    } catch (e) {
      stateErrorText.value = appL10n.profFailedLoadStates;
      CustomSnackbar.show(
        message: appL10n.profFailedLoadStatesTryAgain,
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
    cityTextController.clear();
    availableCities.clear();
    cityErrorText.value = null;
    if (state != null) {
      stateTextController.text = state.stateName;
      fetchCitiesForState(state.stateId);
    } else {
      stateTextController.clear();
    }
  }

  Future<void> fetchCitiesForState(String stateId) async {
    try {
      isLoadingCities.value = true;
      cityErrorText.value = null;
      final cities = await locationService.fetchCities(stateId);
      availableCities.value = cities;
    } catch (e) {
      cityErrorText.value = appL10n.profFailedLoadCities;
      CustomSnackbar.show(
        message: appL10n.profFailedLoadCitiesTryAgain,
        type: SnackbarType.error,
      );
    } finally {
      isLoadingCities.value = false;
    }
  }

  void onCitySelected(CityModel? city) {
    selectedCity.value = city;
    cityErrorText.value = null;
    if (city != null) {
      cityTextController.text = city.cityName;
    } else {
      cityTextController.clear();
    }
  }

  // ── Update profile ────────────────────────────────────────────
  Future<void> updateProfile() async {
    _validateFirstName();
    _validateEmail();
    validateState();
    validateCity();

    if (firstNameText.value.trim().length < 3) {
      firstNameErrorText.value = appL10n.profMin3Characters;
    }
    if (emailText.value.trim().isEmpty) {
      emailErrorText.value = appL10n.emailRequired;
    }

    if (!isManageProfileFormValid) {
      CustomSnackbar.show(
        message: appL10n.profFillRequiredFieldsCorrectly,
        type: SnackbarType.error,
      );
      return;
    }

    isUpdatingProfile.value = true;
    try {
      final response = await _repository.updateProfile(
        firstName: firstNameController.text.trim(),
        lastName: lastNameController.text.trim(),
        email: emailController.text.trim(),
        state: selectedState.value?.stateName ?? '',
        city: selectedCity.value?.cityName ?? '',
      );

      if (response.isSuccess) {
        // Update local profile data
        if (response.data != null) {
          profileData.value = response.data;
        } else {
          // Refresh from API if response doesn't include updated data
          await refreshProfile();
        }
        CustomSnackbar.show(
          message: response.message.isNotEmpty
              ? response.message
              : appL10n.profileUpdated,
          type: SnackbarType.success,
        );
        Get.offAllNamed(AppRoutes.home);
      } else {
        CustomSnackbar.show(
          message: response.message.isNotEmpty
              ? response.message
              : appL10n.profFailedUpdateProfile,
          type: SnackbarType.error,
        );
      }
    } catch (e) {
      LoggerService.to.error('updateProfile error: $e');
      CustomSnackbar.show(
        message: appL10n.profFailedUpdateProfileTryAgain,
        type: SnackbarType.error,
      );
    } finally {
      isUpdatingProfile.value = false;
    }
  }

  // ── Fetch wallet dashboard ───────────────────────────────────
  Future<void> fetchWalletDashboard() async {
    if (GuestSession.isGuest) return; // a guest has no profile or wallet
    isLoadingWallet.value = true;
    try {
      final response = await _repository.fetchWalletDashboard();
      if (response.isSuccess && response.data != null) {
        walletData.value = response.data;
      }
    } catch (e) {
      LoggerService.to.error('fetchWalletDashboard error: $e');
    } finally {
      isLoadingWallet.value = false;
    }
  }

  // ── Cash-Out ──────────────────────────────────────────────────
  final cashOutEligibility = Rxn<CashOutEligibility>();
  final isLoadingCashOutEligibility = false.obs;
  final cashOutHistory = <CashOutHistoryEntry>[].obs;
  final isLoadingCashOutHistory = false.obs;
  final isSubmittingCashOut = false.obs;

  // ── Coin Conversion ───────────────────────────────────────────
  final coinConversionEligibility = Rxn<CoinConversionEligibility>();
  final isLoadingCoinEligibility = false.obs;
  final isConvertingCoins = false.obs;

  Future<void> fetchCashOutEligibility() async {
    isLoadingCashOutEligibility.value = true;
    try {
      cashOutEligibility.value = await _repository.fetchCashOutEligibility();
    } catch (e) {
      LoggerService.to.error('fetchCashOutEligibility error: $e');
    } finally {
      isLoadingCashOutEligibility.value = false;
    }
  }

  Future<bool> requestCashOut(CashOutRequest request) async {
    isSubmittingCashOut.value = true;
    try {
      final result = await _repository.requestCashOut(request);
      final status = result['status'] as String? ?? '';
      final isSuccess =
          status == 'success' ||
          (result['code'] as int? ?? 0) == 200 ||
          (result['code'] as int? ?? 0) == 201;
      if (isSuccess) {
        // Refresh wallet and history after successful cash-out
        await Future.wait([fetchWalletDashboard(), fetchCashOutHistory()]);
        CustomSnackbar.show(
          message: result['message'] as String? ?? appL10n.profCashOutPlaced,
          type: SnackbarType.success,
        );
        return true;
      } else {
        CustomSnackbar.show(
          message: result['message'] as String? ?? appL10n.profCashOutFailed,
          type: SnackbarType.error,
        );
        return false;
      }
    } catch (e) {
      LoggerService.to.error('requestCashOut error: $e');
      CustomSnackbar.show(
        message: e.toString().replaceFirst('Exception: ', ''),
        type: SnackbarType.error,
      );
      return false;
    } finally {
      isSubmittingCashOut.value = false;
    }
  }

  Future<void> fetchCashOutHistory() async {
    isLoadingCashOutHistory.value = true;
    try {
      cashOutHistory.value = await _repository.fetchCashOutHistory();
    } catch (e) {
      LoggerService.to.error('fetchCashOutHistory error: $e');
    } finally {
      isLoadingCashOutHistory.value = false;
    }
  }

  Future<void> fetchCoinConversionEligibility() async {
    if (GuestSession.isGuest) return; // a guest has no profile or wallet
    isLoadingCoinEligibility.value = true;
    try {
      coinConversionEligibility.value = await _repository
          .fetchCoinConversionEligibility();
    } catch (e) {
      LoggerService.to.error('fetchCoinConversionEligibility error: $e');
    } finally {
      isLoadingCoinEligibility.value = false;
    }
  }

  Future<bool> convertCoins(int coinAmount) async {
    isConvertingCoins.value = true;
    try {
      final result = await _repository.convertCoinsToWallet(coinAmount);
      final status = result['status'] as String? ?? '';
      final isSuccess =
          status == 'success' || (result['code'] as int? ?? 0) == 200;
      final message =
          result['message'] as String? ?? result['error'] as String? ?? '';
      if (isSuccess) {
        await fetchWalletDashboard();
        CustomSnackbar.show(
          message: message.isNotEmpty ? message : appL10n.profCoinsConverted,
          type: SnackbarType.success,
        );
        return true;
      } else {
        CustomSnackbar.show(
          message: message.isNotEmpty ? message : appL10n.profConversionFailed,
          type: SnackbarType.error,
        );
        return false;
      }
    } catch (e) {
      LoggerService.to.error('convertCoins error: $e');
      CustomSnackbar.show(
        message: e.toString().replaceFirst('Exception: ', ''),
        type: SnackbarType.error,
      );
      return false;
    } finally {
      isConvertingCoins.value = false;
    }
  }

  // ── Logout ────────────────────────────────────────────────────
  /// Called directly after user confirms logout in the UI.
  /// No dialog here — the caller (_LogoutButton) handles confirmation.
  Future<void> logout() async {
    _repository.logout().catchError((Object e) {
      LoggerService.to.error('logout error: $e');
      return LogoutResponse(status: 'error', code: 0, message: e.toString());
    }).ignore();
    Get.offAllNamed(AppRoutes.login);
  }

  // ── Delete account ────────────────────────────────────────────
  final isDeletingAccount = false.obs;

  /// Deletes the account on the server (after the user confirmed in the UI),
  /// clears this phone's session and returns to the start of the app.
  Future<void> deleteAccount() async {
    if (isDeletingAccount.value) return;
    isDeletingAccount.value = true;
    try {
      final ok = await _repository.deleteAccount();
      if (!ok) throw Exception('Server did not confirm the deletion');
      Get.offAllNamed(AppRoutes.login);
      CustomSnackbar.show(
        message: appL10n.accountDeleted,
        type: SnackbarType.success,
      );
    } catch (e) {
      LoggerService.to.error('deleteAccount error: $e');
      CustomSnackbar.show(
        message: appL10n.deleteAccountFailed,
        type: SnackbarType.error,
      );
    } finally {
      isDeletingAccount.value = false;
    }
  }
}

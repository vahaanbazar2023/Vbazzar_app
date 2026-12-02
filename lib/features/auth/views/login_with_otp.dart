import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:intl_phone_field/countries.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/design_system/design_system.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/utils/input_formatters.dart';
import '../controllers/auth_controller.dart';
import 'login_widgets.dart';
import '../../../core/services/guest_session.dart';
import '../../../routes/app_routes.dart';

class LoginWithOtp extends StatefulWidget {
  const LoginWithOtp({super.key});

  @override
  State<LoginWithOtp> createState() => _LoginWithOtpState();
}

class _LoginWithOtpState extends State<LoginWithOtp> {
  final AuthController controller = Get.find<AuthController>();

  late Country _selectedCountry;
  bool _showReferral = false;

  void _expandIfReferralPresent() {
    if (!_showReferral && controller.referralController.text.isNotEmpty) {
      setState(() => _showReferral = true);
    }
  }

  @override
  void dispose() {
    controller.referralController.removeListener(_expandIfReferralPresent);
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    controller.prefillReferralFromDeepLink();
    _showReferral = controller.referralController.text.isNotEmpty;
    // A deep link arriving later fills the controller; expand when it does.
    controller.referralController.addListener(_expandIfReferralPresent);
    _selectedCountry = countries.firstWhere(
      (c) => c.code == 'IN',
      orElse: () => countries.first,
    );
  }

  void _openCountryPicker() {
    final searchCtrl = TextEditingController();
    List<Country> filtered = List.from(countries);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return Container(
              height: MediaQuery.of(context).size.height * 0.7,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(20.r)),
              ),
              child: Column(
                children: [
                  Container(
                    margin: EdgeInsets.only(top: 12.h),
                    width: 40.w,
                    height: 4.h,
                    decoration: BoxDecoration(
                      color: AppColors.grey300,
                      borderRadius: BorderRadius.circular(2.r),
                    ),
                  ),
                  Padding(
                    padding: EdgeInsets.fromLTRB(16.w, 14.h, 16.w, 10.h),
                    child: Text(
                      context.l10n.inspSelectCountry,
                      style: TextStyle(
                        fontFamily: 'Plus Jakarta Sans',
                        fontSize: 16.sp,
                        fontWeight: FontWeight.w600,
                        color: AppColors.black,
                      ),
                    ),
                  ),
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: 16.w),
                    child: TextField(
                      controller: searchCtrl,
                      decoration: InputDecoration(
                        hintText: context.l10n.inspSearchCountry,
                        prefixIcon: const Icon(Icons.search),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10.r),
                          borderSide: BorderSide(color: AppColors.grey300),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10.r),
                          borderSide: BorderSide(color: AppColors.grey300),
                        ),
                        isDense: true,
                        contentPadding: EdgeInsets.symmetric(vertical: 10.h),
                      ),
                      onChanged: (q) {
                        setModalState(() {
                          filtered = countries
                              .where(
                                (c) =>
                                    c.name.toLowerCase().contains(
                                      q.toLowerCase(),
                                    ) ||
                                    c.dialCode.contains(q),
                              )
                              .toList();
                        });
                      },
                    ),
                  ),
                  SizedBox(height: 8.h),
                  Expanded(
                    child: ListView.builder(
                      itemCount: filtered.length,
                      itemBuilder: (_, i) {
                        final c = filtered[i];
                        final isSelected = c.code == _selectedCountry.code;
                        return ListTile(
                          leading: Text(
                            c.flag ?? '',
                            style: TextStyle(fontSize: 22.sp),
                          ),
                          title: Text(
                            c.name,
                            style: TextStyle(
                              fontFamily: 'Plus Jakarta Sans',
                              fontSize: 13.sp,
                              fontWeight: isSelected
                                  ? FontWeight.w600
                                  : FontWeight.w400,
                              color: AppColors.black,
                            ),
                          ),
                          trailing: Text(
                            '+${c.dialCode}',
                            style: TextStyle(
                              fontFamily: 'Plus Jakarta Sans',
                              fontSize: 13.sp,
                              color: isSelected
                                  ? AppColors.primary
                                  : AppColors.grey500,
                            ),
                          ),
                          selected: isSelected,
                          selectedTileColor: AppColors.primary.withValues(
                            alpha: 0.05,
                          ),
                          onTap: () {
                            setState(() => _selectedCountry = c);
                            Navigator.pop(context);
                          },
                        );
                      },
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F5F5),
      body: Column(
        children: [
          // ── App Header ────────────────────────────────────────
          SafeArea(
            bottom: false,
            child: SizedBox(
              width: double.infinity,
              height: 36.h,
              child: Image.asset(
                'assets/images/png/Top_header_bar.png',
                fit: BoxFit.cover,
                alignment: Alignment.centerRight,
                excludeFromSemantics: true,
              ),
            ),
          ),

          // ── Scrollable body ───────────────────────────────────
          Expanded(
            child: SingleChildScrollView(
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: 8.w),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(height: 8.h),

                    // ── White card ──────────────────────────────
                    Container(
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(20.r),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.06),
                            blurRadius: 16,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Welcome row
                          Padding(
                            padding: EdgeInsets.fromLTRB(
                              20.w,
                              14.h,
                              16.w,
                              12.h,
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      // OTP both logs in and signs up; password only logs in.
                                      Obx(() {
                                        final passwordMode =
                                            controller.isPasswordMode.value;
                                        return Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            FittedBox(
                                              fit: BoxFit.scaleDown,
                                              alignment: Alignment.centerLeft,
                                              child: Text(
                                                passwordMode
                                                    ? context.l10n.inspLogIn
                                                    : context
                                                          .l10n
                                                          .authLogInSignUp,
                                                style: TextStyle(
                                                  fontFamily:
                                                      'Plus Jakarta Sans',
                                                  fontSize: 26.sp,
                                                  fontWeight: FontWeight.w800,
                                                  color: AppColors.black,
                                                  height: 1.1,
                                                ),
                                              ),
                                            ),
                                            FittedBox(
                                              fit: BoxFit.scaleDown,
                                              alignment: Alignment.centerLeft,
                                              child: Text(
                                                passwordMode
                                                    ? context
                                                          .l10n
                                                          .authWithPassword
                                                    : context.l10n.inspWithOtp,
                                                style: TextStyle(
                                                  fontFamily:
                                                      'Plus Jakarta Sans',
                                                  fontSize: 26.sp,
                                                  fontWeight: FontWeight.w800,
                                                  color: AppColors.primary,
                                                  height: 1.1,
                                                ),
                                              ),
                                            ),
                                          ],
                                        );
                                      }),
                                    ],
                                  ),
                                ),
                                // Shield image
                                Image.asset(
                                  'assets/images/png/login_shield.png',
                                  width: 60.w,
                                  height: 66.h,
                                  fit: BoxFit.contain,
                                  errorBuilder: (_, __, ___) =>
                                      const SizedBox(),
                                ),
                              ],
                            ),
                          ),

                          // OTP | Password switch
                          Padding(
                            padding: EdgeInsets.fromLTRB(12.w, 0, 12.w, 12.h),
                            child: const LoginModeToggle(),
                          ),

                          // Input card
                          Container(
                            width: double.infinity,
                            padding: EdgeInsets.all(8.r),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFAFAFA),
                              borderRadius: BorderRadius.circular(16.r),
                              border: Border.all(
                                color: AppColors.grey200,
                                width: 1,
                              ),
                            ),
                            child: Obx(
                              () => controller.isPasswordMode.value
                                  ? const PasswordLoginPanel()
                                  : Column(
                                      children: [
                                        SizedBox(height: 6.h),
                                        Text(
                                          context.l10n.enterYourMobileNumber,
                                          style: TextStyle(
                                            fontFamily: 'Plus Jakarta Sans',
                                            fontSize: 16.sp,
                                            fontWeight: FontWeight.w600,
                                            color: AppColors.black,
                                          ),
                                          textAlign: TextAlign.center,
                                        ),
                                        SizedBox(height: 4.h),
                                        Text(
                                          context.l10n.authNewHereHint,
                                          style: TextStyle(
                                            fontFamily: 'Plus Jakarta Sans',
                                            fontSize: 12.sp,
                                            color: AppColors.grey600,
                                          ),
                                          textAlign: TextAlign.center,
                                        ),
                                        SizedBox(height: 14.h),

                                        // Country picker + phone input
                                        Row(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            // Country picker
                                            GestureDetector(
                                              onTap: _openCountryPicker,
                                              child: Container(
                                                height: 46.r,
                                                padding: EdgeInsets.symmetric(
                                                  horizontal: 10.w,
                                                ),
                                                decoration: BoxDecoration(
                                                  color: Colors.white,
                                                  borderRadius:
                                                      BorderRadius.circular(
                                                        10.r,
                                                      ),
                                                  border: Border.all(
                                                    color: AppColors.grey300,
                                                  ),
                                                ),
                                                child: Row(
                                                  mainAxisSize:
                                                      MainAxisSize.min,
                                                  children: [
                                                    Container(
                                                      width: 32.r,
                                                      height: 32.r,
                                                      decoration: BoxDecoration(
                                                        shape: BoxShape.circle,
                                                        border: Border.all(
                                                          color:
                                                              AppColors.grey200,
                                                          width: 1,
                                                        ),
                                                      ),
                                                      alignment:
                                                          Alignment.center,
                                                      child: Text(
                                                        _selectedCountry.flag ??
                                                            '🏳',
                                                        style: TextStyle(
                                                          fontSize: 18.sp,
                                                        ),
                                                      ),
                                                    ),
                                                    SizedBox(width: 6.w),
                                                    Text(
                                                      '+${_selectedCountry.dialCode}',
                                                      style: TextStyle(
                                                        fontFamily:
                                                            'Plus Jakarta Sans',
                                                        fontSize: 13.sp,
                                                        fontWeight:
                                                            FontWeight.w600,
                                                        color: AppColors.black,
                                                      ),
                                                    ),
                                                    SizedBox(width: 4.w),
                                                    Icon(
                                                      Icons
                                                          .keyboard_arrow_down_rounded,
                                                      size: 16.r,
                                                      color: AppColors.grey500,
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ),
                                            SizedBox(width: 8.w),
                                            // Phone number input
                                            Expanded(
                                              child: Obx(
                                                () => CustomInputField(
                                                  controller: controller
                                                      .phoneController,
                                                  placeholder: context
                                                      .l10n
                                                      .phoneNumberPlaceholder,
                                                  prefixIcon:
                                                      Icons.phone_outlined,
                                                  errorText: controller
                                                      .errorText
                                                      .value,
                                                  validator: (value) =>
                                                      controller
                                                          .validatePhoneNumber(
                                                            context,
                                                            value,
                                                          ),
                                                  showSuccessState: true,
                                                  keyboardType:
                                                      TextInputType.phone,
                                                  textInputAction:
                                                      TextInputAction.done,
                                                  onChanged:
                                                      controller.onPhoneChanged,
                                                  onSubmitted: (_) => controller
                                                      .sendOtp(context),
                                                  inputFormatters: [
                                                    InputFormatters.phoneNumber,
                                                  ],
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                        SizedBox(height: 12.h),

                                        // Referral code — collapsed behind a link unless
                                        // a deep link already supplied one.
                                        if (!_showReferral)
                                          Center(
                                            child: GestureDetector(
                                              onTap: () => setState(
                                                () => _showReferral = true,
                                              ),
                                              child: GradientText(
                                                'Have a referral code?',
                                                style: TextStyle(
                                                  fontFamily:
                                                      'Plus Jakarta Sans',
                                                  fontSize: 12.sp,
                                                  fontWeight: FontWeight.w600,
                                                  decoration:
                                                      TextDecoration.underline,
                                                ),
                                              ),
                                            ),
                                          )
                                        else
                                          Center(
                                            child: SizedBox(
                                              width: 180.w,
                                              child: CustomInputField(
                                                controller: controller
                                                    .referralController,
                                                placeholder: 'Referral code',
                                                prefixIcon: Icons
                                                    .card_giftcard_outlined,
                                                textInputAction:
                                                    TextInputAction.done,
                                                maxLength: 9,
                                                inputFormatters: [
                                                  UpperCaseTextFormatter(),
                                                  FilteringTextInputFormatter.allow(
                                                    RegExp(r'[A-Za-z0-9]'),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                        if (_showReferral)
                                          _buildReferralStatus(context),
                                        SizedBox(height: 12.h),

                                        const LoginConsentBoxes(),
                                        SizedBox(height: 12.h),

                                        // Send OTP button
                                        Obx(() {
                                          final isValid =
                                              controller.isPhoneValid &&
                                              controller.agreedToTerms.value;
                                          return Center(
                                            child: isValid
                                                ? GradientButton.filled(
                                                    text: context.l10n.sendOtp,
                                                    onPressed:
                                                        controller
                                                            .isLoading
                                                            .value
                                                        ? null
                                                        : () => controller
                                                              .sendOtp(context),
                                                    isLoading: controller
                                                        .isLoading
                                                        .value,
                                                    width: 200.w,
                                                    height: 44.h,
                                                  )
                                                : GradientButton.outlined(
                                                    text: context.l10n.sendOtp,
                                                    onPressed: null,
                                                    width: 200.w,
                                                    height: 44.h,
                                                  ),
                                          );
                                        }),
                                        // Browsing needs no account (App Store 5.1.1(v)). A guest sent here
                                        // to sign in uses the same link to go back to browsing.
                                        SizedBox(height: 6.h),
                                        Center(child: _ExploreAsGuestButton()),
                                      ],
                                    ),
                            ),
                          ),

                          SizedBox(height: 10.h),

                          // Privacy note
                          Container(
                            padding: EdgeInsets.symmetric(
                              horizontal: 14.w,
                              vertical: 10.h,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.primary.withValues(alpha: 0.05),
                              borderRadius: BorderRadius.circular(10.r),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.verified_user_outlined,
                                  size: 18.r,
                                  color: AppColors.primary,
                                ),
                                SizedBox(width: 10.w),
                                Expanded(
                                  child: Text(
                                    context.l10n.inspNumberSafeWithUs,
                                    style: TextStyle(
                                      fontFamily: 'Plus Jakarta Sans',
                                      fontSize: 11.sp,
                                      color: AppColors.grey600,
                                      height: 1.5,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),

                    SizedBox(height: 20.h),

                    const LoginHelpSection(),

                    SizedBox(height: 24.h),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

extension _ReferralStatusView on _LoginWithOtpState {
  /// One line under the referral field: checking / "Invited by <name>" / invalid / disabled.
  Widget _buildReferralStatus(BuildContext context) {
    return Obx(() {
      final status = controller.referralStatus.value;
      final l10n = context.l10n;
      String? text;
      Color color = Colors.grey;
      IconData? icon;
      switch (status) {
        case ReferralStatus.checking:
          text = l10n.referralChecking;
          break;
        case ReferralStatus.valid:
          final name = controller.referrerName.value?.trim() ?? '';
          if (name.isNotEmpty) text = l10n.referralInvitedBy(name);
          color = const Color(0xFF2E7D32);
          icon = Icons.check_circle_outline;
          break;
        case ReferralStatus.invalid:
          text = l10n.referralInvalidCode;
          color = const Color(0xFFC62828);
          icon = Icons.error_outline;
          break;
        case ReferralStatus.disabled:
          text = l10n.referralDisabled;
          break;
        case ReferralStatus.idle:
        case ReferralStatus.unavailable:
          break;
      }
      if (text == null) return const SizedBox.shrink();
      return Padding(
        padding: EdgeInsets.only(top: 6.h),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (status == ReferralStatus.checking)
              SizedBox(
                width: 12.w,
                height: 12.w,
                child: const CircularProgressIndicator(strokeWidth: 1.5),
              )
            else if (icon != null)
              Icon(icon, size: 14.sp, color: color),
            SizedBox(width: 6.w),
            Flexible(
              child: Text(
                text,
                style: TextStyle(
                  fontFamily: 'Plus Jakarta Sans',
                  fontSize: 12.sp,
                  color: color,
                ),
              ),
            ),
          ],
        ),
      );
    });
  }
}

class _ExploreAsGuestButton extends StatefulWidget {
  @override
  State<_ExploreAsGuestButton> createState() => _ExploreAsGuestButtonState();
}

class _ExploreAsGuestButtonState extends State<_ExploreAsGuestButton> {
  bool _busy = false;

  Future<void> _go() async {
    if (GuestSession.isGuest) {
      // Already browsing as a guest: just go back to where they were.
      if (Navigator.of(context).canPop()) {
        Get.back();
      } else {
        Get.offAllNamed(AppRoutes.home);
      }
      return;
    }
    setState(() => _busy = true);
    final ok = await GuestSession.browseAsGuest();
    if (!mounted) return;
    setState(() => _busy = false);
    if (!ok) {
      CustomSnackbar.show(
        message: context.l10n.guestSessionFailed,
        type: SnackbarType.error,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return TextButton(
      key: const Key('exploreWithoutSignIn'),
      onPressed: _busy ? null : _go,
      child: _busy
          ? SizedBox(
              width: 18.r,
              height: 18.r,
              child: const CircularProgressIndicator(strokeWidth: 2),
            )
          : Text(
              context.l10n.exploreWithoutSignIn,
              style: TextStyle(
                fontFamily: 'Montserrat',
                fontSize: 13.sp,
                fontWeight: FontWeight.w600,
                color: AppColors.primary,
                decoration: TextDecoration.underline,
                decorationColor: AppColors.primary,
              ),
            ),
    );
  }
}

class UpperCaseTextFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) => newValue.copyWith(text: newValue.text.toUpperCase());
}

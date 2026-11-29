import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/legal_links.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/design_system/molecules/gradient_button.dart';
import '../../../core/design_system/molecules/custom_file_upload_field.dart';
import '../../../core/design_system/molecules/custom_input_field.dart';
import '../../../core/design_system/molecules/inline_dropdown_field.dart';
import '../../../theme/app_fonts.dart';
import '../controllers/insurance_finance_controller.dart';

/// Insurance form tab content.
///
/// Contains all form fields for submitting a vehicle insurance request:
/// Vehicle Number, RC Document, Previous Year Policy, Insurance Type,
/// Claim Status, Aadhar, PAN, and Terms & Conditions.
class InsuranceFormView extends StatelessWidget {
  const InsuranceFormView({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<InsuranceFinanceController>();

    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      child: SingleChildScrollView(
        padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Vehicle Number ──────────────────────────────────
            Obx(
              () => CustomInputField(
                height: 40.h,
                controller: controller.vehicleNoController,
                label: context.l10n.insVehicleNumberLabel,
                placeholder: context.l10n.insEnterVehicleNo,
                prefixIcon: Icons.local_shipping_outlined,
                errorText: controller.vehicleNoError.value.isNotEmpty
                    ? _getErrorMessage(context, controller.vehicleNoError.value)
                    : null,
                onChanged: (value) => controller.validateVehicleNo(value),
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z0-9]')),
                  TextInputFormatter.withFunction((oldValue, newValue) {
                    return newValue.copyWith(
                      text: newValue.text.toUpperCase(),
                      selection: newValue.selection,
                    );
                  }),
                ],
              ),
            ),
            SizedBox(height: 10.h),

            // ── RC Document ─────────────────────────────────────
            Obx(
              () => CustomFileUploadField(
                title: context.l10n.insRcDocumentLabel,
                label: context.l10n.insFileUploadLabel,
                subtitle: context.l10n.insFileUploadSubtitle,
                icon: Icons.cloud_upload,
                onTap: () => controller.pickFiles(controller.rcCopyFiles),
                files: controller.rcCopyFiles.toList(),
                onRemove: (index) =>
                    controller.removeFile(controller.rcCopyFiles, index),
                errorText: controller.rcFileError.value.isNotEmpty
                    ? _getErrorMessage(context, controller.rcFileError.value)
                    : null,
              ),
            ),
            SizedBox(height: 10.h),

            // ── Previous Year Policy ────────────────────────────
            Obx(
              () => CustomFileUploadField(
                title: context.l10n.insPreviousYearPolicy,
                label: context.l10n.insFileUploadLabel,
                subtitle: context.l10n.insFileUploadSubtitle,
                icon: Icons.cloud_upload,
                onTap: () =>
                    controller.pickFiles(controller.previousPolicyFiles),
                files: controller.previousPolicyFiles.toList(),
                onRemove: (index) => controller.removeFile(
                  controller.previousPolicyFiles,
                  index,
                ),
                errorText: null,
              ),
            ),
            SizedBox(height: 10.h),

            // ── Insurance Type ──────────────────────────────────
            Obx(
              () => InlineDropdownField<String>(
                height: 40.h,
                label: context.l10n.insInsuranceTypeLabel,
                value: controller.selectedInsuranceType.value.isNotEmpty
                    ? controller.selectedInsuranceType.value
                    : null,
                items: const ['comprehensive', 'third_party'],
                placeholder: context.l10n.selectInsuranceType,
                prefixIcon: Icons.shield_outlined,
                itemLabel: (item) => item == 'comprehensive'
                    ? context.l10n.comprehensive
                    : context.l10n.thirdParty,
                errorText: controller.insuranceTypeError.value.isNotEmpty
                    ? _getErrorMessage(
                        context,
                        controller.insuranceTypeError.value,
                      )
                    : null,
                onChanged: (value) {
                  controller.selectedInsuranceType.value = value ?? '';
                },
              ),
            ),
            SizedBox(height: 10.h),

            // ── Claim Status ────────────────────────────────────
            Obx(
              () => InlineDropdownField<String>(
                height: 40.h,
                label: context.l10n.insClaimStatusLabel,
                value: controller.selectedClaim.value.isNotEmpty
                    ? controller.selectedClaim.value
                    : null,
                items: const ['yes', 'no'],
                placeholder: context.l10n.insSelectClaimStatus,
                prefixIcon: Icons.assignment_outlined,
                itemLabel: (item) =>
                    item == 'yes' ? context.l10n.yes : context.l10n.no,
                errorText: controller.claimError.value.isNotEmpty
                    ? _getErrorMessage(context, controller.claimError.value)
                    : null,
                onChanged: (value) {
                  controller.selectedClaim.value = value ?? '';
                },
              ),
            ),
            SizedBox(height: 10.h),

            // ── Aadhar Document ─────────────────────────────────
            Obx(
              () => CustomFileUploadField(
                title: context.l10n.aadharDocument,
                label: context.l10n.insFileUploadLabel,
                subtitle: context.l10n.insFileUploadSubtitle,
                icon: Icons.cloud_upload,
                onTap: () => controller.pickFiles(controller.aadharFiles),
                files: controller.aadharFiles.toList(),
                onRemove: (index) =>
                    controller.removeFile(controller.aadharFiles, index),
                errorText: null,
              ),
            ),
            SizedBox(height: 10.h),

            // ── PAN Document ────────────────────────────────────
            Obx(
              () => CustomFileUploadField(
                title: context.l10n.panDocument,
                label: context.l10n.insFileUploadLabel,
                subtitle: context.l10n.insFileUploadSubtitle,
                icon: Icons.cloud_upload,
                onTap: () => controller.pickFiles(controller.panFiles),
                files: controller.panFiles.toList(),
                onRemove: (index) =>
                    controller.removeFile(controller.panFiles, index),
                errorText: null,
              ),
            ),
            SizedBox(height: 10.h),

            // ── Terms & Conditions ──────────────────────────────
            Obx(
              () => Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      SizedBox(
                        width: 24.w,
                        height: 24.w,
                        child: Checkbox(
                          value: controller.isTermsAccepted.value,
                          onChanged: (value) {
                            controller.isTermsAccepted.value = value ?? false;
                          },
                          activeColor: AppColors.primary,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(4.r),
                          ),
                        ),
                      ),
                      SizedBox(width: 8.w),
                      Expanded(
                        child: GestureDetector(
                          onTap: () {
                            controller.isTermsAccepted.value =
                                !controller.isTermsAccepted.value;
                          },
                          child: RichText(
                            text: TextSpan(
                              style: AppFonts.bodyMedium.copyWith(
                                color: AppColors.textPrimary,
                                fontSize: 13.sp,
                              ),
                              children: [
                                TextSpan(text: context.l10n.insAcceptThe),
                                WidgetSpan(
                                  alignment: PlaceholderAlignment.baseline,
                                  baseline: TextBaseline.alphabetic,
                                  child: TermsAndConditionsLink(
                                    text: context.l10n.terms,
                                    fontSize: 13.sp,
                                  ),
                                ),
                                TextSpan(text: context.l10n.insAndConnector),
                                WidgetSpan(
                                  alignment: PlaceholderAlignment.baseline,
                                  baseline: TextBaseline.alphabetic,
                                  child: TermsAndConditionsLink(
                                    text: context.l10n.conditions,
                                    fontSize: 13.sp,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (controller.termsError.value.isNotEmpty)
                    Padding(
                      padding: EdgeInsets.only(top: 6.h, left: 32.w),
                      child: Text(
                        _getErrorMessage(context, controller.termsError.value),
                        style: TextStyle(
                          color: AppColors.error,
                          fontSize: 12.sp,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            SizedBox(height: 14.h),

            // ── Submit Button (Gradient Filled) ─────────────────
            Obx(
              () => Center(
                child: GradientButton.filled(
                  text: context.l10n.submit,
                  onPressed: controller.isSubmitting.value
                      ? null
                      : () => controller.submitInsuranceRequest(),
                  width: 140.w,
                  height: 36.h,
                ),
              ),
            ),
            SizedBox(height: 14.h),
          ],
        ),
      ),
    );
  }

  // ── Helper widgets ──────────────────────────────────────────────

  String _getErrorMessage(BuildContext context, String errorKey) {
    switch (errorKey) {
      case 'vehicleNoRequired':
        return context.l10n.insErrVehicleNoRequired;
      case 'vehicleNoMinLength':
        return context.l10n.vehicleNumberMinLength;
      case 'rcFileRequired':
        return context.l10n.insErrRcRequired;
      case 'insuranceTypeRequired':
        return context.l10n.insErrInsuranceTypeRequired;
      case 'claimRequired':
        return context.l10n.insErrClaimRequired;
      case 'termsRequired':
        return context.l10n.termsAcceptanceRequired;
      default:
        return errorKey;
    }
  }
}

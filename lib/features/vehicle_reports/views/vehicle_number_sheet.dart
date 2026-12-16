import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../../core/design_system/molecules/custom_input_field.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/design_system/molecules/gradient_button.dart';
import '../../../core/extensions/context_extensions.dart';
import '../models/vehicle_report_models.dart';

/// Asks for a vehicle number (home posters). Returns it normalised, or null.
class VehicleNumberSheet extends StatefulWidget {
  const VehicleNumberSheet({super.key, required this.title});
  final String title;

  static Future<String?> show(BuildContext context, {required String title}) {
    return showDialog<String>(
      context: context,
      builder: (_) => VehicleNumberSheet(title: title),
    );
  }

  @override
  State<VehicleNumberSheet> createState() => _VehicleNumberSheetState();
}

class _VehicleNumberSheetState extends State<VehicleNumberSheet> {
  final _ctrl = TextEditingController();
  final _focus = FocusNode();
  String? _error;

  @override
  void initState() {
    super.initState();
    // Open the keyboard once the dialog is on screen: focus must be requested
    // after the dialog's open animation, or iOS shows no keyboard.
    Future.delayed(const Duration(milliseconds: 350), () {
      if (mounted) _focus.requestFocus();
    });
  }

  @override
  void dispose() {
    _ctrl.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _submit() {
    final vn = normalizeVehicleNumber(_ctrl.text);
    if (!isValidVehicleNumber(vn)) {
      setState(() => _error = context.l10n.vrInvalidNumber);
      return;
    }
    Navigator.of(context).pop(vn);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Dialog(
      backgroundColor: AppColors.white,
      surfaceTintColor: Colors.transparent,
      insetPadding: EdgeInsets.symmetric(horizontal: 20.w, vertical: 24.h),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20.r)),
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(20.w, 8.h, 20.w, 20.h),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(top: 10.h),
                    child: Text(
                      widget.title,
                      style: TextStyle(fontSize: 18.sp, fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
                Transform.translate(
                  offset: Offset(12.w, 0),
                  child: IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: Icon(Icons.close_rounded, color: AppColors.grey600, size: 22.sp),
                    tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
                  ),
                ),
              ],
            ),
            SizedBox(height: 4.h),
            Text(
              l10n.vrEnterNumberHint,
              style: TextStyle(fontSize: 12.sp, color: AppColors.grey600),
            ),
            SizedBox(height: 16.h),
            CustomInputField(
              controller: _ctrl,
              focusNode: _focus,
              placeholder: 'MH12AB1234',
              floatingLabel: false,
              prefixIcon: Icons.directions_car_outlined,
              errorText: _error,
              textInputAction: TextInputAction.done,
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z0-9 ]')),
                LengthLimitingTextInputFormatter(14),
                TextInputFormatter.withFunction((o, n) => n.copyWith(text: n.text.toUpperCase())),
              ],
              onChanged: (_) {
                if (_error != null) setState(() => _error = null);
              },
              onSubmitted: (_) => _submit(),
            ),
            SizedBox(height: 18.h),
            Align(
              alignment: Alignment.centerRight,
              child: GradientButton.filled(
                text: l10n.vrContinue,
                onPressed: _submit,
                width: 130.w,
                height: 40.h,
                fontSize: 15.sp,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

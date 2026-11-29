import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:url_launcher/url_launcher.dart';

import '../extensions/context_extensions.dart';
import 'app_colors.dart';

/// Vahaan Bazar's legal pages on the website. Every "Terms & Conditions" / "T&C"
/// mention in the app opens [termsAndConditions].
class LegalLinks {
  LegalLinks._();

  static const termsAndConditions = 'https://www.vahaanbazar.com/terms-and-conditions';
  static const privacyPolicy = 'https://www.vahaanbazar.com/privacy-policy';

  /// Opens [url] in an in-app browser sheet, falling back to the external browser.
  static Future<void> open(String url) async {
    final uri = Uri.parse(url);
    try {
      if (await launchUrl(uri, mode: LaunchMode.inAppBrowserView)) return;
    } catch (_) {
      // Some devices have no in-app browser support; use the external browser.
    }
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  static Future<void> openTerms() => open(termsAndConditions);
}

/// A small "Terms & Conditions" link (underlined, brand colour) that opens the website page.
/// Use it inline via [WidgetSpan] or on its own line.
class TermsAndConditionsLink extends StatelessWidget {
  final double? fontSize;
  final String? text;
  const TermsAndConditionsLink({super.key, this.fontSize, this.text});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: LegalLinks.openTerms,
      child: Semantics(
        link: true,
        child: Text(
          text ?? context.l10n.profSubTermsConditions,
          style: TextStyle(
            fontFamily: 'Montserrat',
            fontSize: fontSize ?? 11.sp,
            fontWeight: FontWeight.w600,
            color: AppColors.primary,
            decoration: TextDecoration.underline,
            decorationColor: AppColors.primary,
          ),
        ),
      ),
    );
  }
}

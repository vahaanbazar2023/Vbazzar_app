import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

import '../../../core/constants/app_assets.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/localisation/app_localizations.dart';
import '../../../core/services/share_service.dart';
import '../../profile/models/wallet_models.dart';
import '../../festive/festive_night.dart';

/// Refer & Earn pieces of the Rewards screen: referral earnings, the coin history and the sheet that opens on
/// "Refer now". A referrer earns coins when a friend signs up (sign-up bonus) and every time that friend pays for a
/// plan (admin-set % of the amount); both show here with the friend's name.

String _coins(double v) =>
    v == v.roundToDouble() ? NumberFormat.decimalPattern('en_IN').format(v.round()) : v.toStringAsFixed(2);

/// Readable name for a coin transaction's source.
String coinSourceLabel(AppLocalizations l10n, String source) {
  switch (source) {
    case 'referral_signup':
      return l10n.rwdSrcReferralSignup;
    case 'referral_bonus':
      return l10n.rwdSrcReferralBonus;
    case 'subscription_purchase':
      return l10n.rwdSrcPurchase;
    case 'promotional':
      return l10n.rwdSrcPromotional;
    case 'festival':
      return l10n.rwdSrcFestival;
    case 'conversion_wallet':
      return l10n.rwdSrcConversion;
    case 'expiry':
      return l10n.rwdSrcExpiry;
    case 'admin_adjustment':
      return l10n.rwdSrcAdmin;
    default:
      return l10n.rwdSrcOther;
  }
}

/// "Refer a friend: you get 500 coins and your friend gets 500 coins!" (+ "Plus 5% of every plan they buy …"),
/// from the admin settings. A backend that doesn't send `referral_offer` yet gets the standard 500 + 500.
List<String> referralOfferLines(AppLocalizations l10n, ReferralOffer? offer) {
  offer ??= ReferralOffer.standard;
  if (!offer.hasAnything) return const [];
  final me = offer.signupCoinsReferrer, friend = offer.signupCoinsReferred;
  return [
    if (me > 0 && friend > 0)
      l10n.rwdYouAndFriendGet(_coins(me), _coins(friend))
    else if (me > 0)
      l10n.rwdYouGetOnSignup(_coins(me))
    else if (friend > 0)
      l10n.rwdFriendGetsOnSignup(_coins(friend)),
    if (offer.purchasePercent > 0) l10n.rwdPlusPurchasePercent(_coins(offer.purchasePercent)),
  ];
}

/// Highlighted offer box at the top of Refer & Earn.
class ReferralOfferBox extends StatelessWidget {
  final ReferralOffer? offer;
  const ReferralOfferBox({super.key, required this.offer});

  @override
  Widget build(BuildContext context) {
    final lines = referralOfferLines(context.l10n, offer);
    if (lines.isEmpty) return const SizedBox.shrink();
    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 12.h),
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [Color(0xFFFFF4DC), Color(0xFFFFE6E6)]),
        borderRadius: BorderRadius.circular(14.r),
        border: Border.all(color: const Color(0xFFF2C46D)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < lines.length; i++) ...[
            if (i > 0) SizedBox(height: 6.h),
            Text(
              lines[i],
              style: TextStyle(
                fontFamily: 'Montserrat',
                fontWeight: i == 0 ? FontWeight.w700 : FontWeight.w600,
                fontSize: i == 0 ? 14.sp : 12.sp,
                height: 1.3,
                color: i == 0 ? AppColors.black : AppColors.textPrimary,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Friends referred + coins from their sign-ups, coins from their payments and the total.
class ReferralEarningsCard extends StatelessWidget {
  final WalletReferralStats stats;
  const ReferralEarningsCard({super.key, required this.stats});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final split = stats.signupCoinsEarned != null && stats.purchaseCoinsEarned != null;
    return Container(
      padding: EdgeInsets.all(14.r),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14.r),
        border: Border.all(color: const Color(0xFFE6E6E6)),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 8, offset: const Offset(0, 2))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.rwdReferralEarnings,
            style: TextStyle(fontFamily: 'Montserrat', fontWeight: FontWeight.w600, fontSize: 14.sp, color: AppColors.black),
          ),
          SizedBox(height: 12.h),
          Row(
            children: [
              Expanded(child: _Stat(label: l10n.rwdFriendsReferred, value: '${stats.totalReferrals}', icon: Icons.group_outlined)),
              SizedBox(width: 8.w),
              Expanded(
                child: _Stat(
                  label: l10n.rwdTotalCoinsEarned,
                  value: _coins(stats.totalCoinsEarned),
                  icon: Icons.stars_rounded,
                  highlight: true,
                ),
              ),
            ],
          ),
          if (split) ...[
            SizedBox(height: 8.h),
            Row(
              children: [
                Expanded(child: _Stat(label: l10n.rwdSignupBonus, value: _coins(stats.signupCoinsEarned!), icon: Icons.person_add_alt_1_outlined)),
                SizedBox(width: 8.w),
                Expanded(
                  child: _Stat(label: l10n.rwdFromFriendsPayments, value: _coins(stats.purchaseCoinsEarned!), icon: Icons.receipt_long_outlined),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final bool highlight;
  const _Stat({required this.label, required this.value, required this.icon, this.highlight = false});

  @override
  Widget build(BuildContext context) {
    final color = highlight ? AppColors.primary : AppColors.textPrimary;
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 9.h),
      decoration: BoxDecoration(
        color: highlight ? AppColors.primary.withValues(alpha: 0.06) : const Color(0xFFF7F7F7),
        borderRadius: BorderRadius.circular(10.r),
      ),
      child: Row(
        children: [
          Icon(icon, size: 20.r, color: color),
          SizedBox(width: 8.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontFamily: 'Montserrat', fontWeight: FontWeight.w700, fontSize: 15.sp, color: color),
                ),
                Text(
                  label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontFamily: 'Montserrat', fontSize: 10.sp, color: AppColors.grey600, height: 1.2),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// One coin credit / debit: what it was for, the friend behind referral coins, when, and ±coins.
class CoinHistoryTile extends StatelessWidget {
  final CoinTransaction tx;
  const CoinHistoryTile({super.key, required this.tx});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final color = tx.isCredit ? AppColors.success : AppColors.error;
    final subtitle = [
      if (tx.friendName != null) l10n.apprFromName(tx.friendName!),
      if (tx.insertedAt != null)
        DateFormat(tx.insertedAt!.year == DateTime.now().year ? 'd MMM, h:mm a' : 'd MMM yyyy').format(tx.insertedAt!),
    ].join(' · ');
    return Container(
      margin: EdgeInsets.only(bottom: 10.h),
      padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 12.h),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14.r),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 6, offset: const Offset(0, 2))],
      ),
      child: Row(
        children: [
          Container(
            width: 40.r,
            height: 40.r,
            decoration: BoxDecoration(shape: BoxShape.circle, color: color.withValues(alpha: 0.10)),
            child: Icon(
              tx.isReferral ? Icons.card_giftcard_rounded : (tx.isCredit ? Icons.add_rounded : Icons.remove_rounded),
              color: color,
              size: 20.r,
            ),
          ),
          SizedBox(width: 12.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  coinSourceLabel(l10n, tx.source),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontFamily: 'Montserrat', fontWeight: FontWeight.w600, fontSize: 13.sp, color: AppColors.textPrimary),
                ),
                if (subtitle.isNotEmpty) ...[
                  SizedBox(height: 2.h),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontFamily: 'Montserrat', fontSize: 10.5.sp, color: AppColors.grey500),
                  ),
                ],
              ],
            ),
          ),
          SizedBox(width: 8.w),
          Text(
            '${tx.isCredit ? '+' : '-'}${l10n.rwdCoinsCount(_coins(tx.amount))}',
            style: TextStyle(fontFamily: 'Montserrat', fontWeight: FontWeight.w700, fontSize: 13.sp, color: color),
          ),
        ],
      ),
    );
  }
}

/// The coin history list, or a short "no coins yet" note.
class CoinHistoryList extends StatelessWidget {
  final List<CoinTransaction> transactions;
  final int? limit;
  const CoinHistoryList({super.key, required this.transactions, this.limit});

  @override
  Widget build(BuildContext context) {
    if (transactions.isEmpty) {
      return Container(
        width: double.infinity,
        padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 18.h),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14.r)),
        child: Text(
          context.l10n.rwdNoCoinsYet,
          textAlign: TextAlign.center,
          style: TextStyle(fontFamily: 'Montserrat', fontSize: 12.sp, color: AppColors.grey600),
        ),
      );
    }
    final shown = limit == null ? transactions : transactions.take(limit!);
    return Column(children: [for (final t in shown) CoinHistoryTile(tx: t)]);
  }
}

/// Shares the user's referral link (or copies the code when sharing is unavailable).
Future<void> shareReferralInvite(BuildContext context, String referralCode, {ReferralOffer? offer}) async {
  if (Get.isRegistered<ShareService>()) {
    // The invite tells the friend what they get on sign-up, when there is something.
    await ShareService.to.shareReferral(
      referralCode: referralCode,
      friendCoins: (offer?.enabled ?? false) ? offer!.signupCoinsReferred : null,
    );
  } else if (referralCode.isNotEmpty) {
    await Clipboard.setData(ClipboardData(text: referralCode));
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(context.l10n.referralCodeCopied),
          backgroundColor: AppColors.success,
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }
}

/// "Refer now": how referring pays, what you have earned, your referral coins and a share button.
Future<void> showReferAndEarnSheet(BuildContext context, WalletDashboardData wallet) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: const Color(0xFFF5F5F5),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20.r))),
    builder: (sheetContext) => ReferAndEarnSheet(wallet: wallet),
  );
}

class ReferAndEarnSheet extends StatelessWidget {
  final WalletDashboardData wallet;
  const ReferAndEarnSheet({super.key, required this.wallet});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final referralCoins = wallet.coinTransactions.where((t) => t.isReferral).toList();
    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.85),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(height: 8.h),
            Container(width: 40.w, height: 4.h, decoration: BoxDecoration(color: AppColors.grey300, borderRadius: BorderRadius.circular(2))),
            Flexible(
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(16.w, 14.h, 16.w, 12.h),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Image.asset(AppAssets.subIconGift, width: 40.r, height: 40.r, fit: BoxFit.contain),
                        SizedBox(width: 12.w),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                l10n.rwdReferSheetTitle,
                                style: TextStyle(fontFamily: 'Montserrat', fontWeight: FontWeight.w700, fontSize: 17.sp, color: AppColors.black),
                              ),
                              SizedBox(height: 2.h),
                              Text(
                                l10n.rwdReferSheetBody,
                                style: TextStyle(fontFamily: 'Montserrat', fontSize: 11.5.sp, height: 1.35, color: AppColors.grey600),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 14.h),
                    ReferralOfferBox(offer: wallet.referralOffer),
                    if (referralOfferLines(l10n, wallet.referralOffer).isNotEmpty) SizedBox(height: 12.h),
                    ReferralEarningsCard(stats: wallet.referralStats),
                    SizedBox(height: 16.h),
                    Text(
                      l10n.rwdYourReferralCoins,
                      style: TextStyle(fontFamily: 'Montserrat', fontWeight: FontWeight.w600, fontSize: 14.sp, color: AppColors.black),
                    ),
                    SizedBox(height: 10.h),
                    CoinHistoryList(transactions: referralCoins),
                  ],
                ),
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(16.w, 4.h, 16.w, 12.h),
              child: SizedBox(
                width: double.infinity,
                height: 46.h,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    side: BorderSide.none,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12.r)),
                  ),
                  onPressed: () => shareReferralInvite(context, wallet.myReferralCode, offer: wallet.referralOffer),
                  icon: Icon(Icons.share_rounded, size: 18.r),
                  label: Text(
                    l10n.rwdShareInvite,
                    style: TextStyle(fontFamily: 'Montserrat', fontWeight: FontWeight.w600, fontSize: 14.sp),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Rewards screen banner: "Earn more, grow your wallet!", the offer line and a small "Refer Now" pill under them
/// that opens Refer & Earn.
class ReferralBanner extends StatelessWidget {
  final VoidCallback onRefer;

  /// "Refer a friend: you get 500 coins …" when known; else the generic line.
  final String? offerLine;
  const ReferralBanner({super.key, required this.onRefer, this.offerLine});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return FestiveNight(builder: (_, night) => Container(
      padding: EdgeInsets.fromLTRB(12.w, 12.h, 12.w, 12.h),
      decoration: BoxDecoration(
        color: night ? festiveCream : AppColors.lightOrange.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(14.r),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Image.asset(AppAssets.subIconGift, width: 36.r, height: 36.r, fit: BoxFit.contain),
          SizedBox(width: 10.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  l10n.apprEarnMoreGrowWallet,
                  style: TextStyle(
                    fontFamily: 'Montserrat',
                    fontWeight: FontWeight.w700,
                    fontSize: 13.sp,
                    height: 1.25,
                    color: AppColors.black,
                  ),
                ),
                SizedBox(height: 3.h),
                Text(
                  offerLine ?? l10n.apprInviteMoreFriends,
                  style: TextStyle(
                    fontFamily: 'Montserrat',
                    fontSize: 11.sp,
                    height: 1.3,
                    fontWeight: offerLine != null ? FontWeight.w600 : FontWeight.w400,
                    color: offerLine != null ? AppColors.primary : AppColors.grey600,
                  ),
                ),
                SizedBox(height: 8.h),
                // Small pill under the text, so the text keeps the full width.
                FestiveGoldRim(child: Material(
                  color: AppColors.primary,
                  borderRadius: BorderRadius.circular(20.r),
                  child: InkWell(
                    // Opens Refer & Earn: earnings, referral coin history and the share button.
                    onTap: onRefer,
                    borderRadius: BorderRadius.circular(20.r),
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 6.h),
                      child: Text(
                        l10n.apprReferNow,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'Montserrat',
                          fontSize: 11.sp,
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                )),
              ],
            ),
          ),
        ],
      ),
    ));
  }
}

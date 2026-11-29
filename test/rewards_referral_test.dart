import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vahaan_mobile_2_0/core/localisation/app_localizations.dart';
import 'package:vahaan_mobile_2_0/features/profile/models/wallet_models.dart';
import 'package:vahaan_mobile_2_0/features/rewards/views/referral_widgets.dart';
import 'package:vahaan_mobile_2_0/theme/theme_config.dart';

/// Refer & Earn: A refers B, gets coins when B signs up and every time B pays.
/// The Rewards screen shows those earnings and the coin history (it only listed wallet money before).
Map<String, dynamic> dashboardJson({bool split = true}) => {
      'my_referral_code': 'VB0000160',
      'wallet_balance': '0.00',
      'reward_coin_balance': '1099.00',
      'transactions': [],
      'referral_stats': {
        'total_referrals': 3,
        'total_coins_earned': '1599.00',
        if (split) 'signup_coins_earned': '1500.00',
        if (split) 'purchase_coins_earned': '99.00',
      },
      'referral_offer': {'enabled': true, 'signup_coins_referrer': 500, 'signup_coins_referred': 500, 'purchase_percent': 5},
      'coin_transactions': [
        {'transaction_type': 'credit', 'source': 'referral_bonus', 'amount': '99.00', 'friend_name': 'Megha',
         'inserted_at': '2026-11-29T10:15:00'},
        {'transaction_type': 'debit', 'source': 'conversion_wallet', 'amount': 500, 'inserted_at': '2026-11-28T09:00:00'},
        {'transaction_type': 'credit', 'source': 'referral_signup', 'amount': '500.00', 'friend_name': 'Megha',
         'inserted_at': '2026-11-20T12:00:00'},
      ],
    };

Widget app(Widget child) => ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => MaterialApp(
        theme: ThemeConfig.lightTheme,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: SingleChildScrollView(child: child)),
      ),
    );

void main() {
  test('dashboard parses coin rows (string or number amounts) and the referral split', () {
    final d = WalletDashboardData.fromJson(dashboardJson());
    expect(d.coinTransactions.map((t) => (t.source, t.amount, t.isCredit, t.friendName)).toList(), [
      ('referral_bonus', 99.0, true, 'Megha'),
      ('conversion_wallet', 500.0, false, null),
      ('referral_signup', 500.0, true, 'Megha'),
    ]);
    expect(d.referralStats.signupCoinsEarned, 1500);
    expect(d.referralStats.purchaseCoinsEarned, 99);
    final old = WalletDashboardData.fromJson(dashboardJson(split: false));
    expect(old.referralStats.signupCoinsEarned, isNull); // older backend: no split, no crash
  });

  testWidgets('earnings card shows friends, sign-up bonus, payment coins and total', (tester) async {
    final d = WalletDashboardData.fromJson(dashboardJson());
    await tester.pumpWidget(app(ReferralEarningsCard(stats: d.referralStats)));
    for (final s in ['Your referral earnings', 'Friends referred', '3', 'Total coins earned', '1,599',
                     'Sign-up bonus', '1,500', "From friends' payments", '99']) {
      expect(find.text(s), findsOneWidget, reason: s);
    }
    await tester.pumpWidget(app(ReferralEarningsCard(stats: WalletDashboardData.fromJson(dashboardJson(split: false)).referralStats)));
    expect(find.text('Sign-up bonus'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('coin history names the reason and the friend', (tester) async {
    final d = WalletDashboardData.fromJson(dashboardJson());
    await tester.pumpWidget(app(CoinHistoryList(transactions: d.coinTransactions)));
    expect(find.text("Friend's payment bonus"), findsOneWidget);
    expect(find.text('Referral sign-up bonus'), findsOneWidget);
    expect(find.text('Converted to wallet'), findsOneWidget);
    expect(find.textContaining('From Megha'), findsNWidgets(2));
    expect(find.text('+99 coins'), findsOneWidget);
    expect(find.text('-500 coins'), findsOneWidget);
    await tester.pumpWidget(app(const CoinHistoryList(transactions: [])));
    expect(find.text('No coins yet. Invite friends to start earning.'), findsOneWidget);
  });

  testWidgets('Refer & Earn sheet: earnings, only referral coins, share button', (tester) async {
    final d = WalletDashboardData.fromJson(dashboardJson());
    await tester.pumpWidget(app(ReferAndEarnSheet(wallet: d)));
    expect(find.text('Refer & Earn'), findsOneWidget);
    expect(find.text('Your referral coins'), findsOneWidget);
    expect(find.text('Converted to wallet'), findsNothing); // not a referral coin
    expect(find.text("Friend's payment bonus"), findsOneWidget);
    expect(find.text('Share invite'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('offer lines: you get N and your friend gets M, plus the % on payments', (tester) async {
    late AppLocalizations l10n;
    await tester.pumpWidget(app(Builder(builder: (c) { l10n = AppLocalizations.of(c)!; return const SizedBox(); })));
    List<String> lines(Map<String, dynamic> j) => referralOfferLines(l10n, ReferralOffer.fromJson(j));
    expect(lines({'enabled': true, 'signup_coins_referrer': 500, 'signup_coins_referred': 500, 'purchase_percent': 5}), [
      '🎉 Refer a friend: you get 500 coins and your friend gets 500 coins!',
      '💰 Plus 5% of every plan they buy, as coins — every time!',
    ]);
    expect(lines({'enabled': true, 'signup_coins_referrer': 1000, 'signup_coins_referred': 250, 'purchase_percent': 0}),
        ['🎉 Refer a friend: you get 1,000 coins and your friend gets 250 coins!']);
    expect(lines({'enabled': true, 'signup_coins_referrer': 0, 'signup_coins_referred': 300, 'purchase_percent': 2.5}),
        ['🎁 Your friend gets 300 coins on sign-up!', '💰 Plus 2.50% of every plan they buy, as coins — every time!']);
    expect(lines({'enabled': false, 'signup_coins_referrer': 500, 'signup_coins_referred': 500}), isEmpty);
    expect(referralOfferLines(l10n, null), ['🎉 Refer a friend: you get 500 coins and your friend gets 500 coins!']); // older backend
  });

  testWidgets('invite message names the coins the friend gets', (tester) async {
    late AppLocalizations l10n;
    await tester.pumpWidget(app(Builder(builder: (c) { l10n = AppLocalizations.of(c)!; return const SizedBox(); })));
    final msg = l10n.coreShareReferralTextCoins('500', 'https://www.vahaanbazar.com/open/referral?ref=VB1');
    expect(msg, contains('get *500 reward coins FREE!*'));
    expect(msg, contains('https://www.vahaanbazar.com/open/referral?ref=VB1'));
    expect(l10n.coreShareReferralText('U'), contains('Join with my link'));
  });

  testWidgets('Refer & Earn sheet shows the offer box', (tester) async {
    await tester.pumpWidget(app(ReferAndEarnSheet(wallet: WalletDashboardData.fromJson(dashboardJson()))));
    expect(find.text('🎉 Refer a friend: you get 500 coins and your friend gets 500 coins!'), findsOneWidget);
    expect(find.text('💰 Plus 5% of every plan they buy, as coins — every time!'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

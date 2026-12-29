import 'package:get/get.dart';
import '../features/salvage_auction/views/salvage_saved_screen.dart';
import '../features/salvage_auction/views/salvage_my_bids_screen.dart';
import '../features/salvage_auction/views/salvage_vehicle_detail_screen.dart';
import '../features/salvage_auction/views/salvage_vehicles_screen.dart';
import '../features/splash/views/splash_screen.dart';
import '../features/splash/splash_binding.dart';
import '../features/introduction/views/intro_screen.dart';
import '../features/introduction/intro_binding.dart';
import '../features/language/views/language_selection_screen.dart';
import '../features/language/bindings/language_binding.dart';
import '../features/auth/views/login_with_otp.dart';
import '../features/auth/views/verify_otp.dart';
import '../features/auth/views/complete_profile_screen.dart';
import '../features/auth/auth_binding.dart';
import '../features/main_shell/views/main_shell_screen.dart';
import '../features/auction/services/vehicle_listing_service.dart';
import '../features/main_shell/bindings/main_shell_binding.dart';
import '../features/profile/views/profile_screen.dart';
import '../features/profile/views/manage_profile_view.dart';
import '../features/profile/views/wallet_dashboard_view.dart';
import '../features/profile/views/initiate_refund_view.dart';
import '../features/profile/controllers/initiate_refund_controller.dart';
import '../features/profile/profile_binding.dart';
import '../features/subscription/views/subscription_screen.dart';
import '../features/subscription/views/subscription_confirm_screen.dart';
import '../features/subscription/views/my_subscription_screen.dart';
import '../features/subscription/views/wallet_payment_screen.dart';
import '../features/subscription/controllers/subscription_controller.dart';
import '../features/subscription/controllers/subscription_confirm_controller.dart';
import '../features/subscription/models/subscription_plan.dart';
import '../features/payment/controllers/payment_controller.dart';
import '../features/auction/views/auction_type_screen.dart';
import '../features/auction/views/auction_category_screen.dart';
import '../features/auction/views/autction_tab.dart';
import '../features/auction/views/acution_vechile_listing.dart';
import '../features/auction/views/acution_vechile_detail.dart';
import '../features/auction/views/my_bids_view.dart';
import '../features/auction/views/my_wins_view.dart';
import '../features/auction/views/my_gate_passes_view.dart';
import '../features/auction/views/my_wishlist_view.dart';
import '../features/auction/auction_binding.dart';
import '../features/auction/services/vehicle_excel_download_service.dart';
import '../features/auction/controllers/auction_category_controller.dart';
import '../features/auction/vehicle_listing_binding.dart';
import '../features/auction/controllers/my_bids_wins_controller.dart';
import '../features/auction/controllers/wishlist_controller.dart';
import '../features/auction/controllers/watchlist_controller.dart';
import 'app_routes.dart';
import '../features/chatbot/chat_binding.dart';
import '../features/chatbot/views/chat_screen.dart';
import '../features/buy_and_sell/views/buy_sell_home_view.dart';
import '../features/buy_and_sell/views/sell_view.dart';
import '../features/buy_and_sell/views/buy_vehicle_listings_view.dart';
import '../features/buy_and_sell/views/buy_vehicle_details_view.dart';
import '../features/buy_and_sell/buy_sell_binding.dart';
import '../features/buy_and_sell/controllers/vehicle_detail_controller.dart';
import '../features/buy_and_sell/data/repositories/buy_sell_repository_impl.dart';
import '../features/approved_vehicles/approved_vehicle_binding.dart';
import '../features/approved_vehicles/views/buy_sell_landing_screen.dart';
import '../features/approved_vehicles/views/category_selection_screen.dart';
import '../features/approved_vehicles/views/vehicle_listings_screen.dart';
import '../features/approved_vehicles/views/vehicle_detail_screen.dart';
import '../features/approved_vehicles/views/sell_vehicle_form_screen.dart';
import '../features/approved_vehicles/views/my_bookings_screen.dart';
import '../features/spare_and_fms/spare_fms_binding.dart';
import '../features/spare_and_fms/views/spare_fms_home_view.dart';
import '../features/spare_and_fms/views/fms_detail_view.dart';
import '../features/spare_and_fms/views/shop_list_view.dart';
import '../features/spare_and_fms/views/spare_orders_view.dart';
import '../features/insurance_and_finance/insurance_finance_binding.dart';
import '../features/insurance_and_finance/views/insurance_finance_view.dart';
import '../features/insurance_and_finance/views/my_quotes_view.dart';
import '../features/service_support/bindings/service_support_binding.dart';
import '../features/service_support/views/service_support_view.dart';
import '../features/service_support/views/service_provider_list_view.dart';
import '../features/inspection_valuation/bindings/inspection_valuation_binding.dart';
import '../features/inspection_valuation/views/inspection_home_view.dart';
import '../features/inspection_valuation/views/customer_valuation_form_view.dart';
import '../features/inspection_valuation/views/agent_valuation_form_view.dart';
import '../features/inspection_valuation/views/my_inspections_view.dart';
import '../features/inspection_valuation/views/inspection_detail_view.dart';
import '../features/search/views/search_screen.dart';
import '../features/notifications/views/notification_screen.dart';
import '../features/notifications/controllers/notification_controller.dart'
    as nc;
import '../features/search/controllers/search_controller.dart' as sc;
import '../features/profile/views/cash_out_screen.dart';
import '../features/partner/partner_binding.dart';
import '../features/partner/views/partner_with_us_view.dart';
import '../core/extensions/context_extensions.dart';
import '../core/services/guest_session.dart';
import '../features/vehicle_reports/views/my_vehicle_reports_view.dart';

class AppPages {
  AppPages._();

  static final pages = <GetPage>[
    GetPage(
      name: AppRoutes.splash,
      page: () => const SplashScreen(),
      binding: SplashBinding(),
    ),
    GetPage(
      name: AppRoutes.introduction,
      page: () => const IntroScreen(),
      binding: IntroBinding(),
      transition: Transition.fade,
    ),
    GetPage(
      name: AppRoutes.languageSelection,
      page: () => const LanguageSelectionScreen(),
      binding: LanguageBinding(),
      transition: Transition.rightToLeft,
    ),
    GetPage(
      name: AppRoutes.login,
      page: () => const LoginWithOtp(),
      binding: AuthBinding(),
      transition: Transition.rightToLeft,
    ),
    GetPage(
      name: AppRoutes.loginWithOtp,
      page: () => const LoginWithOtp(),
      binding: AuthBinding(),
      transition: Transition.rightToLeft,
    ),
    GetPage(
      name: AppRoutes.verifyOtp,
      page: () => const VerifyOTP(),
      binding: AuthBinding(),
      transition: Transition.rightToLeft,
    ),
    GetPage(
      name: AppRoutes.completeProfile,
      middlewares: [SignInRequiredMiddleware()],
      page: () => const CompleteProfileScreen(),
      binding: AuthBinding(),
      transition: Transition.rightToLeft,
    ),
    GetPage(
      name: AppRoutes.home,
      page: () => const MainShellScreen(),
      binding: MainShellBinding(),
      transition: Transition.fade,
    ),
    GetPage(
      name: AppRoutes.profile,
      page: () => const ProfileScreen(),
      binding: ProfileBinding(),
      transition: Transition.rightToLeft,
    ),
    GetPage(
      name: AppRoutes.manageProfile,
      middlewares: [SignInRequiredMiddleware()],
      page: () => const ManageProfileView(),
      binding: ProfileBinding(),
      transition: Transition.rightToLeft,
    ),
    GetPage(
      name: AppRoutes.walletDashboard,
      middlewares: [SignInRequiredMiddleware()],
      page: () => const WalletDashboardView(),
      binding: ProfileBinding(),
      transition: Transition.rightToLeft,
    ),
    GetPage(
      name: AppRoutes.subscription,
      page: () {
        final args = Get.arguments as Map<String, dynamic>? ?? {};
        final source =
            (args['subscription_source'] ?? args['source'] ?? 'SUBT001')
                as String;
        final prebuiltPlan = args['prebuilt_plan'] as SubscriptionPlan?;
        final knownKeys = {
          'subscription_source',
          'source',
          'title',
          'subtitle',
          'prebuilt_plan',
        };
        final extraArgs = Map<String, dynamic>.fromEntries(
          args.entries.where((e) => !knownKeys.contains(e.key)),
        );
        return SubscriptionScreen(
          subscriptionSource: source,
          title: args['title'] as String? ?? appL10n.coreChooseAPlan,
          subtitle:
              args['subtitle'] as String? ?? appL10n.selectSubscriptionSubtitle,
          prebuiltPlan: prebuiltPlan,
          extraArgs: extraArgs,
        );
      },
      transition: Transition.rightToLeft,
    ),
    GetPage(
      name: AppRoutes.subscriptionConfirm,
      middlewares: [SignInRequiredMiddleware()],
      page: () => const SubscriptionConfirmScreen(),
      binding: BindingsBuilder(() {
        Get.put(PaymentController());
        final args = Get.arguments as Map<String, dynamic>? ?? {};
        // Extract extra args (anything beyond plan/source) to carry through
        // to post-payment handlers (e.g. pending_vehicle_id for inspection).
        final knownKeys = {'plan', 'source'};
        final extraArgs = Map<String, dynamic>.fromEntries(
          args.entries.where((e) => !knownKeys.contains(e.key)),
        );
        Get.lazyPut(
          () => SubscriptionConfirmController(
            planArg: args['plan'] as dynamic,
            sourceArg: args['source'] as String?,
            extraArgs: extraArgs,
          ),
        );
      }),
      transition: Transition.rightToLeft,
    ),
    GetPage(
      name: AppRoutes.mySubscriptions,
      page: () => const MySubscriptionScreen(),
      binding: BindingsBuilder(() {
        Get.lazyPut(() => MySubscriptionController());
      }),
      transition: Transition.rightToLeft,
    ),
    GetPage(
      name: AppRoutes.auctionType,
      page: () => const AuctionTypeScreen(),
      binding: AuctionBinding(),
      transition: Transition.rightToLeft,
    ),
    GetPage(
      name: AppRoutes.auctionCategory,
      page: () => const AuctionCategoryScreen(),
      binding: BindingsBuilder(() {
        Get.lazyPut(() => AuctionCategoryController());
      }),
      transition: Transition.rightToLeft,
    ),
    GetPage(
      name: AppRoutes.auctionListings,
      page: () => const AuctionTab(),
      binding: AuctionBinding(),
      transition: Transition.rightToLeft,
    ),
    GetPage(
      name: AppRoutes.vehicleListings,
      page: () => const AuctionVehicleListingScreen(),
      binding: VehicleListingBinding(),
      transition: Transition.rightToLeft,
    ),
    GetPage(
      name: AppRoutes.vehicleDetail,
      page: () => const AuctionVehicleDetailScreen(),
      transition: Transition.rightToLeft,
    ),
    GetPage(
      name: AppRoutes.salvageAuctions,
      middlewares: [SignInRequiredMiddleware()],
      page: () =>
          const AuctionCategoryScreen(tag: AuctionCategoryScreen.salvageTag),
      binding: BindingsBuilder(() {
        Get.lazyPut(
          () => AuctionCategoryController(salvage: true),
          tag: AuctionCategoryScreen.salvageTag,
        );
      }),
      transition: Transition.rightToLeft,
    ),
    GetPage(
      name: AppRoutes.salvageVehicles,
      middlewares: [SignInRequiredMiddleware()],
      page: () => const SalvageVehiclesScreen(),
      binding: BindingsBuilder(() {
        if (!Get.isRegistered<VehicleExcelDownloadService>()) {
          Get.lazyPut(() => VehicleExcelDownloadService());
        }
      }),
      transition: Transition.rightToLeft,
    ),
    GetPage(
      name: AppRoutes.salvageVehicleDetail,
      middlewares: [SignInRequiredMiddleware()],
      page: () => const SalvageVehicleDetailScreen(),
      transition: Transition.rightToLeft,
    ),
    GetPage(
      name: AppRoutes.salvageMyBids,
      middlewares: [SignInRequiredMiddleware()],
      page: () => const SalvageMyBidsScreen(),
      transition: Transition.rightToLeft,
    ),
    GetPage(
      name: AppRoutes.salvageMyWins,
      middlewares: [SignInRequiredMiddleware()],
      page: () => const SalvageMyWinsScreen(),
      transition: Transition.rightToLeft,
    ),
    GetPage(
      name: AppRoutes.salvageWatchlist,
      middlewares: [SignInRequiredMiddleware()],
      page: () => const SalvageSavedScreen.watchlist(),
      transition: Transition.rightToLeft,
    ),
    GetPage(
      name: AppRoutes.salvageWishlist,
      middlewares: [SignInRequiredMiddleware()],
      page: () => const SalvageSavedScreen.wishlist(),
      transition: Transition.rightToLeft,
    ),
    GetPage(
      name: AppRoutes.myBids,
      middlewares: [SignInRequiredMiddleware()],
      page: () => const MyBidsView(),
      binding: BindingsBuilder(() {
        Get.lazyPut(() => MyBidsController());
      }),
      transition: Transition.rightToLeft,
    ),
    GetPage(
      name: AppRoutes.myWins,
      middlewares: [SignInRequiredMiddleware()],
      page: () => const MyWinsView(),
      binding: BindingsBuilder(() {
        Get.lazyPut(() => MyWinsController());
      }),
      transition: Transition.rightToLeft,
    ),
    GetPage(
      name: AppRoutes.myGatePasses,
      middlewares: [SignInRequiredMiddleware()],
      page: () => const MyGatePassesView(),
      transition: Transition.rightToLeft,
    ),
    GetPage(
      name: AppRoutes.myWishlist,
      middlewares: [SignInRequiredMiddleware()],
      page: () => const MyWishlistView(),
      binding: BindingsBuilder(() {
        // WishlistController needs the listing service, which is otherwise only
        // registered by the auction listing screen — so opening Wishlist
        // directly (e.g. from Profile) used to crash.
        if (!Get.isRegistered<VehicleListingService>()) {
          Get.lazyPut<VehicleListingService>(() => VehicleListingService());
        }
        Get.lazyPut(() => WishlistController());
      }),
      transition: Transition.rightToLeft,
    ),
    GetPage(
      name: AppRoutes.myWatchlist,
      middlewares: [SignInRequiredMiddleware()],
      page: () => const MyWatchlistView(),
      binding: BindingsBuilder(() {
        if (!Get.isRegistered<VehicleListingService>()) {
          Get.lazyPut<VehicleListingService>(() => VehicleListingService());
        }
        Get.lazyPut(() => WatchlistController());
      }),
      transition: Transition.rightToLeft,
    ),
    GetPage(
      name: AppRoutes.walletPayment,
      middlewares: [SignInRequiredMiddleware()],
      page: () {
        final args = Get.arguments as Map<String, dynamic>;
        // Pass all extra args through so INSPECTION/SUBT003 etc. keep
        // pending_vehicle_id and category_code for post-payment navigation.
        final knownKeys = {'plan', 'source'};
        final extraArgs = Map<String, dynamic>.fromEntries(
          args.entries.where((e) => !knownKeys.contains(e.key)),
        );
        return WalletPaymentScreen(
          plan: args['plan'],
          source: args['source'] ?? '',
          extraArgs: extraArgs,
        );
      },
      binding: BindingsBuilder(() {
        Get.put(PaymentController());
      }),
      transition: Transition.rightToLeft,
    ),
    // ── Buy & Sell ──────────────────────────────────────────────
    GetPage(
      name: AppRoutes.buySellHome,
      page: () => const BuySellHomeView(),
      binding: BuySellBinding(),
      transition: Transition.rightToLeft,
    ),
    GetPage(
      name: AppRoutes.sellVehicle,
      middlewares: [SignInRequiredMiddleware()],
      page: () => const SellVehicleView(),
      binding: BuySellBinding(),
      transition: Transition.rightToLeft,
    ),
    GetPage(
      name: AppRoutes.buyVehicleListings,
      page: () => const BuyVehicleListingsView(),
      binding: BindingsBuilder(() {
        Get.lazyPut(
          () => BuyVehicleController(repository: BuySellRepositoryImpl()),
        );
      }),
      transition: Transition.rightToLeft,
    ),
    GetPage(
      name: AppRoutes.buyVehicleDetail,
      page: () => const BuyVehicleDetailsView(),
      binding: BindingsBuilder(() {
        if (!Get.isRegistered<BuyVehicleController>()) {
          Get.put(
            BuyVehicleController(repository: BuySellRepositoryImpl()),
            permanent: false,
          );
        }
      }),
      transition: Transition.rightToLeft,
    ),
    // ── Approved Vehicles ─────────────────────────────────────
    GetPage(
      name: AppRoutes.approvedVehicleBuySell,
      page: () => const BuySellLandingScreen(),
      binding: ApprovedVehicleBinding(),
      transition: Transition.rightToLeft,
    ),
    GetPage(
      name: AppRoutes.approvedVehicleCategory,
      page: () => const CategorySelectionScreen(),
      binding: ApprovedVehicleBinding(),
      transition: Transition.rightToLeft,
    ),
    GetPage(
      name: AppRoutes.approvedVehicleListings,
      page: () => const VehicleListingsScreen(),
      binding: ApprovedVehicleBinding(),
      transition: Transition.rightToLeft,
    ),
    GetPage(
      name: AppRoutes.approvedVehicleDetail,
      page: () => const VehicleDetailScreen(),
      binding: ApprovedVehicleBinding(),
      transition: Transition.rightToLeft,
    ),
    GetPage(
      name: AppRoutes.approvedVehicleSellForm,
      middlewares: [SignInRequiredMiddleware()],
      page: () => const SellVehicleFormScreen(),
      binding: ApprovedVehicleBinding(),
      transition: Transition.rightToLeft,
    ),
    GetPage(
      name: AppRoutes.approvedVehicleMyBookings,
      middlewares: [SignInRequiredMiddleware()],
      page: () => const MyBookingsScreen(),
      binding: ApprovedVehicleBinding(),
      transition: Transition.rightToLeft,
    ),
    GetPage(
      name: AppRoutes.approvedVehicleMyInspections,
      middlewares: [SignInRequiredMiddleware()],
      page: () => const MyBookingsScreen(),
      binding: ApprovedVehicleBinding(),
      transition: Transition.rightToLeft,
    ),
    // ── Spare & FMS ──────────────────────────────────────────
    GetPage(
      name: AppRoutes.spareFms,
      page: () => const SpareFmsHomeView(),
      binding: SpareFmsBinding(),
      transition: Transition.rightToLeft,
    ),
    GetPage(
      name: AppRoutes.spareDetail,
      page: () => const FmsDetailView(),
      // Opened from the home screen and search too, where the FMS screens'
      // controller isn't registered yet.
      binding: SpareFmsBinding(),
      transition: Transition.rightToLeft,
    ),
    GetPage(
      name: AppRoutes.shopList,
      page: () => const ShopListView(),
      binding: SpareFmsBinding(),
      transition: Transition.rightToLeft,
    ),
    GetPage(
      name: AppRoutes.spareOrders,
      middlewares: [SignInRequiredMiddleware()],
      page: () => const SpareOrdersView(),
      binding: SpareFmsBinding(),
      transition: Transition.rightToLeft,
    ),
    // ── Initiate Refund ──────────────────────────────────────
    GetPage(
      name: AppRoutes.initiateRefund,
      middlewares: [SignInRequiredMiddleware()],
      page: () => const InitiateRefundView(),
      binding: BindingsBuilder(() {
        Get.lazyPut(() => InitiateRefundController());
      }),
      transition: Transition.rightToLeft,
    ),
    // ── Insurance & Finance ─────────────────────────────────
    GetPage(
      name: AppRoutes.insuranceFinance,
      page: () => const InsuranceFinanceView(),
      binding: InsuranceFinanceBinding(),
      transition: Transition.rightToLeft,
    ),
    GetPage(
      name: AppRoutes.myQuotes,
      middlewares: [SignInRequiredMiddleware()],
      page: () => const MyQuotesView(),
      binding: InsuranceFinanceBinding(),
      transition: Transition.rightToLeft,
    ),
    // ── Service Support ────────────────────────────────────────
    GetPage(
      name: AppRoutes.serviceSupport,
      page: () => const ServiceSupportView(),
      binding: ServiceSupportBinding(),
      transition: Transition.rightToLeft,
    ),
    GetPage(
      name: AppRoutes.serviceSupportListView,
      page: () => const ServiceProviderListView(),
      binding: ServiceSupportBinding(),
      transition: Transition.rightToLeft,
    ),
    // ── Inspection & Valuation ─────────────────────────────────
    GetPage(
      name: AppRoutes.inspectionHome,
      page: () => const InspectionHomeView(),
      binding: InspectionValuationBinding(),
      transition: Transition.rightToLeft,
    ),
    GetPage(
      name: AppRoutes.customerValuationForm,
      middlewares: [SignInRequiredMiddleware()],
      page: () => const CustomerValuationFormView(),
      binding: InspectionValuationBinding(),
      transition: Transition.rightToLeft,
    ),
    GetPage(
      name: AppRoutes.agentValuationForm,
      middlewares: [SignInRequiredMiddleware()],
      page: () => const AgentValuationFormView(),
      binding: InspectionValuationBinding(),
      transition: Transition.rightToLeft,
    ),
    GetPage(
      name: AppRoutes.myInspections,
      middlewares: [SignInRequiredMiddleware()],
      page: () => const MyInspectionsView(),
      binding: InspectionValuationBinding(),
      transition: Transition.rightToLeft,
    ),
    GetPage(
      name: AppRoutes.inspectionDetail,
      middlewares: [SignInRequiredMiddleware()],
      page: () => const InspectionDetailView(),
      binding: InspectionValuationBinding(),
      transition: Transition.rightToLeft,
    ),
    GetPage(
      name: AppRoutes.notifications,
      middlewares: [SignInRequiredMiddleware()],
      page: () => const NotificationScreen(),
      binding: BindingsBuilder(() {
        Get.lazyPut(() => nc.NotificationController());
      }),
      transition: Transition.rightToLeft,
    ),
    // ── Search ─────────────────────────────────────────────────
    GetPage(
      name: AppRoutes.search,
      page: () => const SearchScreen(),
      binding: BindingsBuilder(() {
        Get.lazyPut(() => sc.SearchController());
      }),
      transition: Transition.rightToLeft,
    ),
    // ── Vaani chatbot ──────────────────────────────────────────
    GetPage(
      name: AppRoutes.chatbot,
      page: () => const ChatScreen(),
      binding: ChatBinding(),
      transition: Transition.downToUp,
    ),
    // ── Wallet Cash-Out ────────────────────────────────────────
    GetPage(
      name: AppRoutes.cashOut,
      middlewares: [SignInRequiredMiddleware()],
      page: () => const CashOutScreen(),
      transition: Transition.rightToLeft,
    ),
    GetPage(
      name: AppRoutes.partnerWithUs,
      middlewares: [SignInRequiredMiddleware()],
      page: () => const PartnerWithUsView(),
      binding: PartnerBinding(),
      transition: Transition.rightToLeft,
    ),
    GetPage(
      name: AppRoutes.myVehicleReports,
      middlewares: [SignInRequiredMiddleware()],
      page: () => const MyVehicleReportsView(),
      transition: Transition.rightToLeft,
    ),
  ];
}

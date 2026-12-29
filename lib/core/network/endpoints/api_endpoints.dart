class ApiEndpoints {
  ApiEndpoints._();

  static const String subscriptionPrefix = '/api/v1/subscription';

  // ─── Auth ────────────────────────────────────────────────────
  static const String login = '/api/v2/auth/login';
  static const String verifyOtp = '/api/v2/auth/verify-otp';
  static const String completeProfile = '/api/v2/auth/complete-profile';
  // Password sign-in (v1). An account created by OTP has no password until the
  // user sets one through the forgot-password flow below.
  static const String passwordLogin = '/api/v1/auth/login';
  static const String forgotPasswordSendOtp = '/api/v1/auth/forgot-password/send-otp';
  static const String forgotPasswordReset = '/api/v1/auth/forgot-password/reset';
  static const String logout = '/api/v1/auth/logout';
  static const String refreshToken = '/api/v1/auth/refresh-token';
  // GET/PUT — current / change the app language (Bearer). The language chosen before login is
  // sent on login + verify-otp instead.
  static const String userLanguage = '/api/v2/auth/language';
  // POST — delete the signed-in user's account (Bearer). Wipes personal data, revokes every token.
  static const String deleteAccount = '/api/v2/auth/delete-account';
  // POST (API key only) — browse-only guest token for people who skip sign-in.
  static const String guestSession = '/api/v2/auth/guest-session';

  // ─── Revvot (finance buying power) ───────────────────────────
  static const String revvotSessions = '/api/v1/revvot/sessions';
  static String revvotSession(String id) => '/api/v1/revvot/sessions/$id';

  // ─── User / Profile ──────────────────────────────────────────
  static const String profile = '/api/v1/dashboard/profile';
  static const String updateProfile = '/api/v1/dashboard/profile-update';
  static const String activitySummary = '/api/v1/dashboard/activity-summary';
  static const String changePassword = '/api/v1/dashboard/change-password';

  // ─── Dashboard ───────────────────────────────────────────────
  static const String categoriesHome = '/api/v1/dashboard/categories-home';
  static const String dashboardHome = '/api/v2/dashboard/home';
  static const String globalSearch = '/api/v1/dashboard/global-search';

  // ─── Push Notifications ──────────────────────────────────────
  static const String notificationPrefix = '/api/v1/push-notifications';
  static const String notificationHistory =
      '$notificationPrefix/history/search';
  static const String notificationMarkRead =
      '$notificationPrefix/history/read-status/by-user';
  static String notificationMarkOneRead(int id) =>
      '$notificationPrefix/history/$id/read-status';

  // ─── Subscription ───────────────────────────────────────────────
  static const String mySubscriptions = '$subscriptionPrefix/my-subscriptions';
  static const String subscriptionListing =
      '$subscriptionPrefix/subscription-listing';
  static const String comboListing = '$subscriptionPrefix/combo-listing';
  static const String walletEligibility = '/api/v1/wallet/eligibility';
  static const String walletDashboard = '/api/v1/wallet/dashboard';

  // ─── Vehicles ────────────────────────────────────────────────
  static const String vehicles = '/vehicles';
  static String vehicleById(String id) => '/vehicles/$id';

  // ─── Payments ─────────────────────────────────────────────────
  static const String paymentPrefix = '/api/v1/payments';
  static const String paymentInitiate = '$paymentPrefix/initiate';
  static const String paymentSuccess = '$paymentPrefix/success';
  static const String paymentFailure = '$paymentPrefix/failure';
  static const String paymentPayuHash = '$paymentPrefix/payu-hash';

  // ─── Notifications ───────────────────────────────────────────
  static const String notifications = '/notifications';

  // ─── Buy & Sell ─────────────────────────────────────────────
  static const String buySellPrefix = '/api/v1/sell-buy';
  static const String vehicleCategories = '$buySellPrefix/vehicle-categories';
  static const String vehicleBrands = '$buySellPrefix/vehicle-brands';
  static const String vehicleListings = '$buySellPrefix/vehicle-listings';
  static const String vehicleTyres = '$buySellPrefix/tyres';
  static const String sellVehicle = '$buySellPrefix/sell-vehicle';
  static const String sellLead = '$buySellPrefix/sell-lead';
  static const String listSellVehicles = '$buySellPrefix/list-sell-vehicles';
  static const String updateSellVehicles =
      '$buySellPrefix/update-sell-vehicles';
  static const String updateSellVehicleFiles =
      '$buySellPrefix/update-sell-vehicles-files';
  static const String listBuySubscribedVehicles =
      '$buySellPrefix/list-buy-subscribed-vehicles';
  static const String vehicleCategoryFormFields =
      '$buySellPrefix/vehicle-category-form-fields';
  static const String vehicleCategoryFilters =
      '$buySellPrefix/vehicle-category-filters';
  static const String vehicleCategoryListByFilters =
      '$buySellPrefix/vehicle-category-list-by-filters';
  static const String sbVehicleSold = '$buySellPrefix/sb-vehicle-sold';
  static const String userInterest = '$buySellPrefix/user-interest';
  static const String vehicleAccessStatus =
      '$buySellPrefix/vehicle-access-status';
  static String sellBuyVehicleById(String sbVehicleId) =>
      '$buySellPrefix/vehicle/$sbVehicleId';

  // ─── Locations ────────────────────────────────────────────────
  static const String locationPrefix = '/api/v1/locations';
  static const String states = '$locationPrefix/states';
  static const String cities = '$locationPrefix/cities';

  // ─── Auction ──────────────────────────────────────────────────
  static const String auctionPrefix = '/api/v1/auctions';

  // ─── Salvage auctions (insurance salvage vehicles) ───────────
  static const String salvagePrefix = '/api/v1/salvage-auctions';
  static const String salvageAuctionListings = '$salvagePrefix/auction-listings';
  static const String salvageVehicleListings = '$salvagePrefix/vehicle-listings';
  static const String salvageCategoryCounts = '$salvagePrefix/category-counts';
  static const String salvageInsurers = '$salvagePrefix/insurers';
  static const String salvageVehicleExcelDownload =
      '$salvagePrefix/vehicle-excel-download';
  static const String salvageVehicleDetails = '$salvagePrefix/vehicle-details';
  static const String salvageBid = '$salvagePrefix/bid';
  static const String salvageWishlistToggle = '$salvagePrefix/wishlist/toggle';
  static const String salvageWatchlistToggle = '$salvagePrefix/watchlist/toggle';
  static const String salvageAutoBidToggle = '$salvagePrefix/auto-bid/toggle';
  static const String salvageMyBids = '$salvagePrefix/my-bids';
  static const String salvageMyWins = '$salvagePrefix/my-wins';
  static const String salvageBidLimit = '$salvagePrefix/bid-limit';
  static const String salvageWinningLetter = '$salvagePrefix/winning-letter';

  // ─── Auction plan add-ons (approved vehicles / salvage auction) ──
  static const String planAddonsMy = '/api/v1/plan-addons/my';
  static const String planAddonsBuy = '/api/v1/plan-addons/buy';

  // ─── Auction Inspection / Gate Pass ──────────────────────────
  static const String inspectionPrefix = '/api/v1/auction-inspection';
  static const String inspectionRequests = '$inspectionPrefix/requests';
  static const String inspectionDocumentsUpload =
      '$inspectionPrefix/documents/upload';
  static const String inspectionChargeEstimate =
      '$inspectionPrefix/charge-estimate';
  static String inspectionRequestDetail(String id) => '$inspectionRequests/$id';
  static String inspectionPaymentOptions(String id) =>
      '$inspectionRequests/$id/payment-options';
  static const String myGatePasses = '$inspectionPrefix/gate-passes';
  static String inspectionGatePassDownload(String inspectionId) =>
      '${inspectionGatePass(inspectionId)}/download';
  static String inspectionGatePass(String inspectionId) =>
      '$inspectionRequests/$inspectionId/gate-pass';
  static const String liveAuctionCategoryCounts =
      '$auctionPrefix/live-auction-category-counts';
  static const String auctionListings =
      '$auctionPrefix/auction-listings-pagination';
  static const String auctionVehicleListings =
      '$auctionPrefix/vehicle-listings-pagination';

  /// Banks / NBFCs for the auction "Client Name" filter (auction_bank_master).
  static const String auctionBanks = '$auctionPrefix/auction-banks';
  static const String placeBid = '$auctionPrefix/auction-vehicle-bid';

  static const String myBids = '$auctionPrefix/my-bids';
  static const String myWins = '$auctionPrefix/my-wins';
  static const String myBidsPaginated =
      '$auctionPrefix/auction-my-bids-pagination';
  static const String myWinsPaginated =
      '$auctionPrefix/auction-my-wins-pagination';
  static const String wishlistToggle = '$auctionPrefix/wishlist/toggle';
  /// Auction watchlist — separate from the wishlist; auto-bid lives on watchlisted vehicles.
  static const String watchlistToggle = '$auctionPrefix/watchlist/toggle';
  static const String autoBidToggle = '$auctionPrefix/auto-bid/toggle';
  static const String winningLetter = '$auctionPrefix/winning-letter';
  static const String updateInsuranceInterest =
      '$auctionPrefix/update-insurance-interest';
  static const String regions = '$locationPrefix/regions';
  static String statesByRegion(String regionId) =>
      '$locationPrefix/regions/$regionId/states';
  static const String vehicleSearch = '$auctionPrefix/vehicle-search';
  static const String auctionRefundInitiate =
      '/api/v1/dashboard/auction-refund-initiate';
  static const String vehicleExcelDownload =
      '$auctionPrefix/vehicle-excel-download';
  static const String auctionCategoriesList =
      '/api/v1/admin-panel/modules/auctions/categories/list';

  // ─── Spare & FMS ────────────────────────────────────────────
  static const String spareFmsPrefix = '/api/v1/spares-fms';
  static const String listSpares = '$spareFmsPrefix/list-spares';
  static const String listShops = '$spareFmsPrefix/list-shops';
  static const String userSpareInterest = '$spareFmsPrefix/user-spare-interest';
  static const String userShopSubscription =
      '$spareFmsPrefix/user-shop-subscription';
  static const String userShopNumberAccess =
      '$spareFmsPrefix/user-shop-subscription'; // same endpoint, number_access_subscription: yes
  static const String userSparesOrdersListing =
      '$spareFmsPrefix/user-spares-orders-listing';

  // ─── Service Support ─────────────────────────────────────────
  static const String serviceSupportPrefix = '/api/v1/service-support';
  static const String listMechanics = '$serviceSupportPrefix/list-mechanics';
  static const String userMechanicSubscription =
      '$serviceSupportPrefix/user-mechanic-subscription';

  // ─── Partner with us ─────────────────────────────────────────
  static const String partnerPrefix = '/api/v1/partner';
  static const String partnerRequest = '$partnerPrefix/request';
  static const String partnerMyRequest = '$partnerPrefix/my-request';

  // Paid vehicle reports (RC / challan / valuation via Bilapi)
  static const String vehicleLookupPrefix = '/api/v1/vehicle-lookup';
  static const String vehicleLookupPurchase = '$vehicleLookupPrefix/purchase';
  static const String vehicleLookupMyPurchases = '$vehicleLookupPrefix/my-purchases';
  static String vehicleLookupStatus(String vehicleNumber) =>
      '$vehicleLookupPrefix/${Uri.encodeComponent(vehicleNumber)}/status';
  static String vehicleLookupReport(String vehicleNumber, String reportType) =>
      '$vehicleLookupPrefix/${Uri.encodeComponent(vehicleNumber)}/$reportType';

  // ─── Vendor portal & vendor self-service ─────────────────────
  static const String vendorPortalPrefix = '/api/v1/vendor-portal';
  static const String vendorPortalSummary = '$vendorPortalPrefix/summary';
  static const String vendorPortalInventory = '$vendorPortalPrefix/inventory';
  static const String vendorPortalInventoryUpdate =
      '$vendorPortalPrefix/inventory-update';
  static const String vendorPortalSpareUpdate =
      '$vendorPortalPrefix/spare-update';
  static const String vendorPortalMyOrders = '$vendorPortalPrefix/my-orders';
  static const String vendorPortalOrderStatus =
      '$vendorPortalPrefix/order-status';
  static const String spareFmsVendorPrefix = '/api/v1/spares-fms-vendor';

  // ─── Insurance & Finance ────────────────────────────────────
  static const String insuranceFinancePrefix = '/api/v1/insurance-finance';
  static const String insuranceRequest =
      '$insuranceFinancePrefix/insurance-request';
  static const String financeRequest =
      '$insuranceFinancePrefix/finance-request';
  static const String vehicleQuotes = '$insuranceFinancePrefix/vehicle-quotes';
  static const String vehicleListingsQuotes =
      '$insuranceFinancePrefix/vehicle-listings-quotes';

  // ─── Share & Refer ────────────────────────────────────────────
  static const String sharePrefix = '/api/v1/share';
  static const String generateShareLink = '$sharePrefix/generate-link';
  static const String referralLink = '$sharePrefix/referral-link';
  // API-key only (no Bearer): callable on the signup screen before login.
  static const String validateReferralCode =
      '$sharePrefix/validate-referral-code';
  static const String resolveShareLink = '$sharePrefix/resolve';
  static const String attributionSession = '$sharePrefix/attribution-session';

  // ─── Wallet Cash-Out ──────────────────────────────────────────
  static const String walletCashOutPrefix = '/api/v1/wallet/cash-out';
  static const String walletCashOutEligibility =
      '$walletCashOutPrefix/eligibility';
  static const String walletCashOut = walletCashOutPrefix;
  static const String walletCashOutHistory = '$walletCashOutPrefix/history';

  // ─── Reward Coins ─────────────────────────────────────────────
  static const String rewardCoinsPrefix = '/api/v1/reward-coins';
  static const String rewardCoinsBalance = '$rewardCoinsPrefix/balance';
  static const String rewardCoinsTransactions =
      '$rewardCoinsPrefix/transactions';
  static const String rewardCoinsConversionEligibility =
      '$rewardCoinsPrefix/conversion-eligibility';
  static const String rewardCoinsConvertToWallet =
      '$rewardCoinsPrefix/convert-to-wallet';

  // ─── Inspection & Valuation ────────────────────────────────
  static const String inspectionValuationPrefix =
      '/api/v1/inspection-valuation';
  static const String valuationDropdownOptions =
      '$inspectionValuationPrefix/valuation-dropdown-options';
  static const String customerInspectionForm =
      '$inspectionValuationPrefix/customer-inspection-form';
  static const String agentValuationForm =
      '$inspectionValuationPrefix/agent-valuation-form';
  static const String myInspections =
      '$inspectionValuationPrefix/my-inspections';
}

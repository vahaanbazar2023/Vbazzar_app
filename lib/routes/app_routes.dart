class AppRoutes {
  AppRoutes._();

  static const splash = '/';
  static const introduction = '/introduction';
  static const languageSelection = '/language-selection';
  static const login = '/login';
  static const loginWithOtp = '/login-with-otp';
  static const verifyOtp = '/verify-otp';
  static const completeProfile = '/complete-profile';
  static const home = '/home';

  /// Not a registered page: ads with this value switch the main shell to its Rewards tab (AdTapActions).
  static const rewards = '/rewards';
  static const profile = '/profile';
  static const manageProfile = '/manage-profile';
  static const walletDashboard = '/wallet-dashboard';
  static const subscription = '/subscription';
  static const subscriptionConfirm = '/subscription/confirm';
  static const mySubscriptions = '/my-subscriptions';
  static const auctionType = '/auction';
  static const auctionCategory = '/auction/category';
  static const auctionListings = '/auction/listings';
  static const vehicleListings = '/auction/vehicle-listings';
  static const vehicleDetail = '/auction/vehicle-detail';
  static const myBids = '/auction/my-bids';
  static const myWins = '/auction/my-wins';
  static const myWishlist = '/auction/my-wishlist';
  static const myWatchlist = '/auction/my-watchlist';
  static const myGatePasses = '/auction/my-gate-passes';
  static const salvageAuctions = '/salvage';
  static const salvageVehicles = '/salvage/vehicles';
  static const salvageVehicleDetail = '/salvage/vehicle-detail';
  static const salvageMyBids = '/salvage/my-bids';
  static const salvageMyWins = '/salvage/my-wins';
  static const salvageWatchlist = '/salvage/watchlist';
  static const salvageWishlist = '/salvage/wishlist';
  static const walletPayment = '/subscription/wallet-payment';

  // Buy & Sell
  static const buySellHome = '/buy-sell-home';
  static const sellVehicle = '/sell-vehicle';
  static const buyVehicleListings = '/buy-vehicle-listings';
  static const buyVehicleDetail = '/buy-vehicle-detail';

  // Approved Vehicles
  static const approvedVehicleBuySell = '/approved-vehicle-buy-sell';
  static const approvedVehicleCategory = '/approved-vehicle-category';
  static const approvedVehicleListings = '/approved-vehicle-listings';
  static const approvedVehicleDetail = '/approved-vehicle-detail';
  static const approvedVehicleSellForm = '/approved-vehicle-sell-form';
  static const approvedVehicleMyBookings = '/approved-vehicle-my-bookings';
  static const approvedVehicleMyInspections =
      '/approved-vehicle-my-inspections';

  // Spare & FMS
  static const spareFms = '/spare-fms';
  static const spareDetail = '/spare-detail';
  static const shopList = '/shop-list';
  static const spareOrders = '/spare-orders';

  // Insurance & Finance
  static const insuranceFinance = '/insurance-finance';
  static const myQuotes = '/my-quotes';

  // Service Support
  static const serviceSupport = '/service-support';
  static const serviceSupportListView = '/service-support-list';

  // Initiate Refund
  static const initiateRefund = '/initiate-refund';

  // Search
  static const search = '/search';
  static const chatbot = '/chatbot';

  // Notifications
  static const notifications = '/notifications';

  // Inspection & Valuation
  static const inspectionHome = '/inspection-home';
  static const customerValuationForm = '/customer-valuation-form';
  static const agentValuationForm = '/agent-valuation-form';
  static const myInspections = '/my-inspections';
  static const inspectionDetail = '/inspection-detail';

  // Wallet Cash-Out
  static const cashOut = '/wallet/cash-out';

  // Partner with us (Vendor / Mechanic / Spare Part Shop)
  static const partnerWithUs = '/partner-with-us';
  static const myVehicleReports = '/my-vehicle-reports';
}

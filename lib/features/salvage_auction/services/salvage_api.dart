import 'package:dio/dio.dart';
import 'package:get/get.dart' hide Response;

import '../../../core/network/endpoints/api_endpoints.dart';
import '../../../core/network/network_service.dart';
import '../models/salvage_models.dart';

/// Calls the salvage auction routes (/api/v1/salvage-auctions). The user comes from the token.
///
/// Rule errors come back as [SalvageApiException]: 400 / 404 ones with HTTP 200 and `status: error`, 403 ones
/// (SALVAGE_ACCESS_REQUIRED, BID_EXCEEDS_LIMIT, NO_ACTIVE_SUBSCRIPTION) with HTTP 403.
class SalvageApi {
  SalvageApi({NetworkService? network}) : _injected = network;

  final NetworkService? _injected;
  NetworkService get _network => _injected ?? Get.find<NetworkService>();

  Future<Map<String, dynamic>> _post(
    String path,
    Map<String, dynamic> body,
  ) async {
    try {
      final res = await _network.post(path, data: body);
      return unwrapSalvageResponse(res.data);
    } on DioException catch (e) {
      final data = e.response?.data;
      if (data is Map)
        unwrapSalvageResponse(data); // throws the server's rule error
      rethrow;
    }
  }

  Future<Map<String, dynamic>> _get(String path) async {
    try {
      final res = await _network.get(path);
      return unwrapSalvageResponse(res.data);
    } on DioException catch (e) {
      final data = e.response?.data;
      if (data is Map) unwrapSalvageResponse(data);
      rethrow;
    }
  }

  Future<({List<SalvageAuction> auctions, SalvagePagination pagination})>
  auctions({
    String tab = SalvageTab.live,
    String? vehicleType,
    String? insurerName,
    int page = 1,
    int pageSize = 20,
  }) async {
    final data = await _post(ApiEndpoints.salvageAuctionListings, {
      'tab': tab,
      if (vehicleType != null && vehicleType.isNotEmpty)
        'vehicle_type': vehicleType,
      if (insurerName != null && insurerName.isNotEmpty)
        'insurer_name': insurerName,
      'page': page,
      'page_size': pageSize,
    });
    final list = data['auctions'];
    return (
      auctions: (list is List ? list : const [])
          .map(SalvageAuction.fromJson)
          .toList(),
      pagination: SalvagePagination.fromJson(data['pagination']),
    );
  }

  Future<SalvageVehiclePage> vehicles({
    String? auctionId,
    String? tab,
    String? search,
    String? vehicleType,
    String? lossType,
    String? state,
    String? city,
    String? insurerName,
    bool wishlistedOnly = false,
    bool watchlistedOnly = false,
    int page = 1,
    int pageSize = 20,
  }) async {
    final data = await _post(ApiEndpoints.salvageVehicleListings, {
      if (auctionId != null && auctionId.isNotEmpty) 'auction_id': auctionId,
      if (tab != null && tab.isNotEmpty) 'tab': tab,
      if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
      for (final (key, value) in [
        ('vehicle_type', vehicleType),
        ('loss_type', lossType),
        ('state', state),
        ('city', city),
        ('insurer_name', insurerName),
      ])
        if (value != null && value.isNotEmpty) key: value,
      if (wishlistedOnly) 'wishlisted_only': true,
      if (watchlistedOnly) 'watchlisted_only': true,
      'page': page,
      'page_size': pageSize,
    });
    return SalvageVehiclePage.fromJson(data);
  }

  Future<SalvageVehicle> vehicle(String vehicleId) async {
    final data = await _post(ApiEndpoints.salvageVehicleDetails, {
      'vehicle_id': vehicleId,
    });
    return SalvageVehicle.fromJson(data);
  }

  Future<SalvageBidResult> placeBid({
    required String auctionId,
    required String vehicleId,
    required double amount,
  }) async {
    final data = await _post(ApiEndpoints.salvageBid, {
      'auction_id': auctionId,
      'vehicle_id': vehicleId,
      'bid_amount': amount,
    });
    return SalvageBidResult.fromJson(data);
  }

  /// Returns the new wishlist state.
  Future<bool> toggleWishlist(String vehicleId) async {
    final data = await _post(ApiEndpoints.salvageWishlistToggle, {
      'vehicle_id': vehicleId,
    });
    return data['is_wishlisted'] == true;
  }

  /// Returns the new watchlist and auto-bid state (leaving the watchlist switches auto-bid off).
  Future<({bool watchlisted, bool autoBid})> toggleWatchlist(
    String vehicleId,
  ) async {
    final data = await _post(ApiEndpoints.salvageWatchlistToggle, {
      'vehicle_id': vehicleId,
    });
    return (
      watchlisted: data['is_watchlisted'] == true,
      autoBid: data['is_auto_bid_enabled'] == true,
    );
  }

  Future<({bool enabled, SalvageBidResult result})> setAutoBid(
    String vehicleId,
    bool enabled,
  ) async {
    final data = await _post(ApiEndpoints.salvageAutoBidToggle, {
      'vehicle_id': vehicleId,
      'enabled': enabled,
    });
    return (
      enabled: data['is_auto_bid_enabled'] == true,
      result: SalvageBidResult.fromJson(data),
    );
  }

  Future<SalvageMyBidPage> myBids({
    bool wins = false,
    String? search,
    int page = 1,
    int pageSize = 20,
  }) async {
    final data = await _post(
      wins ? ApiEndpoints.salvageMyWins : ApiEndpoints.salvageMyBids,
      {
        if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
        'page': page,
        'page_size': pageSize,
      },
    );
    return SalvageMyBidPage.fromJson(data);
  }

  Future<SalvageBidLimit> bidLimit() async {
    return SalvageBidLimit.fromJson(await _get(ApiEndpoints.salvageBidLimit));
  }

  /// URL of the winning letter PDF for an approved bid.
  Future<String> winningLetterUrl({
    required String auctionId,
    required String vehicleId,
  }) async {
    final data = await _post(ApiEndpoints.salvageWinningLetter, {
      'auction_id': auctionId,
      'vehicle_id': vehicleId,
    });
    return '${data['file_url'] ?? ''}';
  }
}

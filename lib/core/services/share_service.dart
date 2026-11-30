import 'dart:io';

import 'package:dio/dio.dart';
import 'package:get/get.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../network/network_service.dart';
import '../network/endpoints/api_endpoints.dart';
import '../services/logger_service.dart';
import '../storage/secure_storage_service.dart';
import '../storage/storage_keys.dart';
import '../extensions/context_extensions.dart';

/// ShareService — calls the backend generate-link API and opens the
/// native share sheet with the returned share_url.
///
/// API: POST /api/v1/share/generate-link (platform: app)
/// Response: { data: { share_url, short_url, referral_code, ... } }
///
/// Links shared from the app are `https://www.vahaanbazar.com/open/{type}/{id}?ref=…`.
/// Only /open/* is claimed by the app (App Links / Universal Links), so they open
/// the app; without the app the website sends Android to the Play Store, iOS to the
/// App Store and desktop to the web page. Links shared from the website have no
/// /open prefix and stay in the browser.
///
/// Every vehicle / auction share carries the vehicle's first photo: the backend
/// returns it as `image_url` (or the screen passes it), and it is attached to
/// the share sheet with the text. The link's preview (og:image on WhatsApp etc.)
/// shows the same photo.
class ShareService extends GetxService {
  static ShareService get to => Get.find();

  static const _appLinkBase = 'https://www.vahaanbazar.com/open';

  // ── Share buy vehicle ──────────────────────────────────────────

  Future<void> shareVehicle({
    required String sbVehicleId,
    String? vehicleName,
    String? brandName,
    String? modelName,
    String? year,
    String? categoryName,
    String? imageUrl,
  }) async {
    final displayName = _buildName(
      vehicleName: vehicleName,
      brandName: brandName,
      modelName: modelName,
      categoryName: categoryName,
    );

    String shareUrl;
    String? image = imageUrl;

    try {
      final resp = await NetworkService.to.post(
        ApiEndpoints.generateShareLink,
        data: {
          'content_type': 'buy_vehicle',
          'content_id': sbVehicleId,
          'platform': 'app',
          if (displayName.isNotEmpty) 'title': displayName,
          if (imageUrl != null && imageUrl.isNotEmpty) 'image_url': imageUrl,
        },
      );

      shareUrl = _extractUrl(resp.data);
      image = _nonEmpty(image) ?? _extractField(resp.data, 'image_url');
      LoggerService.to.info('[ShareService] Vehicle link generated: $shareUrl');
    } catch (e) {
      LoggerService.to.error('[ShareService] generate-link failed: $e');
      // Fallback — build the same app link locally
      shareUrl = await _localLink('vehicle', sbVehicleId);
    }
    if (shareUrl.isEmpty) shareUrl = await _localLink('vehicle', sbVehicleId);

    final text = _buildVehicleShareText(
      name: displayName,
      year: year,
      url: shareUrl,
    );

    await _shareWithImage(
      text: text,
      subject: displayName.isNotEmpty
          ? appL10n.coreShareVehicleSubject(displayName)
          : appL10n.coreShareVehicleSubjectFallback,
      imageUrl: image,
      fileStem: sbVehicleId,
    );
  }

  // ── Share approved vehicle / auction / auction vehicle ─────────

  /// Site path per content type (mirrors the backend link builder).
  static const _sitePaths = <String, String>{
    'approved_vehicle': 'approved-vehicle',
    'live_auction': 'auction',
    'upcoming_auction': 'auction',
    'closed_auction': 'auction',
    'auction_vehicle': 'auction-vehicle',
  };

  /// Asks the backend for a link carrying the sharer's referral code, plus the
  /// content's first photo (`image_url`). If the API is unreachable, builds the
  /// same URL locally so sharing still works (the screen's own photo, if any,
  /// is still attached).
  Future<({String url, String? imageUrl})> _linkFor(
    String contentType,
    String contentId, {
    String? imageUrl,
  }) async {
    try {
      final resp = await NetworkService.to.post(
        ApiEndpoints.generateShareLink,
        data: {
          'content_type': contentType,
          'content_id': contentId,
          'platform': 'app',
          if (_nonEmpty(imageUrl) != null) 'image_url': imageUrl,
        },
      );
      final url = _extractUrl(resp.data);
      if (url.isNotEmpty) {
        return (
          url: url,
          imageUrl: _nonEmpty(imageUrl) ?? _extractField(resp.data, 'image_url'),
        );
      }
    } catch (e) {
      LoggerService.to.error('[ShareService] generate-link($contentType) failed: $e');
    }
    return (
      url: await _localLink(_sitePaths[contentType] ?? 'vehicle', contentId),
      imageUrl: _nonEmpty(imageUrl),
    );
  }

  /// App link built on the device when the API can't be reached.
  Future<String> _localLink(String path, String? contentId, {String? ref}) async {
    final userId =
        ref ?? await SecureStorageService.to.read(StorageKeys.userId) ?? '';
    final id = (contentId ?? '').isNotEmpty ? '/$contentId' : '';
    return '$_appLinkBase/$path$id${userId.isNotEmpty ? '?ref=$userId' : ''}';
  }

  Future<void> shareApprovedVehicle({
    required String approvedVehicleId,
    String? name,
    int? year,
    double? price,
    String? imageUrl,
  }) async {
    final link = await _linkFor('approved_vehicle', approvedVehicleId, imageUrl: imageUrl);
    final url = link.url;
    final title = (name ?? '').trim().isNotEmpty ? name!.trim() : 'Approved vehicle';
    final lines = <String>[
      '🚛 *$title*',
      if (year != null && year > 0) '📅 Year: $year',
      if (price != null && price > 0) '💰 Price: ₹${price.toStringAsFixed(price % 1 == 0 ? 0 : 2)}',
      '',
      'Check out this approved vehicle on Vahaan Bazar:\n$url',
    ];
    await _shareWithImage(
      text: lines.join('\n'),
      subject: title,
      imageUrl: link.imageUrl,
      fileStem: approvedVehicleId,
    );
  }

  /// [auctionType]: live_auction | upcoming_auction | closed_auction
  Future<void> shareAuction({
    required String auctionId,
    String auctionType = 'live_auction',
    String? title,
  }) async {
    final link = await _linkFor(auctionType, auctionId);
    final name = (title ?? '').trim().isNotEmpty ? title!.trim() : 'Auction $auctionId';
    await _shareWithImage(
      text: '🔨 *$name*\n\nJoin this auction on Vahaan Bazar:\n${link.url}',
      subject: name,
      imageUrl: link.imageUrl,
      fileStem: auctionId,
    );
  }

  Future<void> shareAuctionVehicle({
    required String vehicleId,
    String? name,
    String? auctionId,
    String? imageUrl,
  }) async {
    final link = await _linkFor('auction_vehicle', vehicleId, imageUrl: imageUrl);
    final title = (name ?? '').trim().isNotEmpty ? name!.trim() : 'Auction vehicle';
    await _shareWithImage(
      text: '🚛 *$title*'
          '${(auctionId ?? '').isNotEmpty ? '\n🔨 Auction: $auctionId' : ''}'
          '\n\nSee this vehicle on Vahaan Bazar:\n${link.url}',
      subject: title,
      imageUrl: link.imageUrl,
      fileStem: vehicleId,
    );
  }

  // ── Share referral link ────────────────────────────────────────

  Future<void> shareReferral({String? referralCode}) async {
    String shareUrl;

    try {
      final resp = await NetworkService.to.post(
        ApiEndpoints.referralLink,
        data: {
          'content_type': 'referral',
          'platform': 'app',
          if (referralCode != null && referralCode.isNotEmpty)
            'referral_code': referralCode,
        },
      );
      shareUrl = _extractUrl(resp.data);
      LoggerService.to.info('[ShareService] Referral link: $shareUrl');
    } catch (e) {
      LoggerService.to.error('[ShareService] referral-link failed: $e');
      shareUrl = await _localLink('referral', null, ref: referralCode);
    }
    if (shareUrl.isEmpty) {
      shareUrl = await _localLink('referral', null, ref: referralCode);
    }

    await Share.share(
      appL10n.coreShareReferralText(shareUrl),
      subject: appL10n.coreShareReferralSubject,
    );
  }

  // ── Helpers ────────────────────────────────────────────────────

  static const _maxImageBytes = 8 * 1024 * 1024;

  /// Opens the share sheet with the vehicle's first photo attached and [text]
  /// as its caption. Falls back to text only when there is no photo or it
  /// can't be downloaded quickly, so a share never fails because of the image.
  Future<void> _shareWithImage({
    required String text,
    required String subject,
    String? imageUrl,
    required String fileStem,
  }) async {
    final file = await _downloadImage(imageUrl, fileStem);
    if (file != null) {
      try {
        await Share.shareXFiles(
          [XFile(file.path, mimeType: _mimeType(file.path))],
          text: text,
          subject: subject,
        );
        return;
      } catch (e) {
        LoggerService.to.error('[ShareService] image share failed, sharing text: $e');
      }
    }
    await Share.share(text, subject: subject);
  }

  Future<File?> _downloadImage(String? url, String fileStem) async {
    final u = _nonEmpty(url);
    if (u == null || !u.startsWith('http')) return null;
    try {
      final dir = await getTemporaryDirectory();
      final safeStem = fileStem.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '');
      final file = File('${dir.path}/vahaanbazar_${safeStem.isEmpty ? 'vehicle' : safeStem}${_extension(u)}');
      // A plain Dio: image URLs are public CDN / S3 links, not API calls.
      final resp = await Dio(BaseOptions(
        connectTimeout: const Duration(seconds: 6),
        receiveTimeout: const Duration(seconds: 10),
        responseType: ResponseType.bytes,
      )).get<List<int>>(u);
      final bytes = resp.data;
      if (resp.statusCode != 200 || bytes == null || bytes.isEmpty || bytes.length > _maxImageBytes) {
        return null;
      }
      await file.writeAsBytes(bytes, flush: true);
      return file;
    } catch (e) {
      LoggerService.to.error('[ShareService] image download failed: $e');
      return null;
    }
  }

  static String _extension(String url) {
    final path = Uri.tryParse(url)?.path.toLowerCase() ?? '';
    for (final ext in ['.png', '.webp', '.jpeg', '.jpg']) {
      if (path.endsWith(ext)) return ext;
    }
    return '.jpg';
  }

  static String _mimeType(String path) {
    if (path.endsWith('.png')) return 'image/png';
    if (path.endsWith('.webp')) return 'image/webp';
    return 'image/jpeg';
  }

  static String? _nonEmpty(String? v) {
    final t = v?.trim() ?? '';
    return t.isEmpty ? null : t;
  }

  String? _extractField(dynamic responseData, String key) {
    if (responseData is Map) {
      final data = responseData['data'];
      if (data is Map) return _nonEmpty(data[key]?.toString());
    }
    return null;
  }

  String _extractUrl(dynamic responseData) {
    try {
      if (responseData is Map) {
        final data = responseData['data'];
        if (data is Map) {
          final url =
              (data['short_url'] as String?)?.trim() ??
              (data['share_url'] as String?)?.trim() ??
              '';
          if (url.isNotEmpty) return url;
        }
      }
    } catch (_) {}
    return '';
  }

  String _buildName({
    String? vehicleName,
    String? brandName,
    String? modelName,
    String? categoryName,
  }) {
    final brand = (brandName ?? '').trim();
    final model = (modelName ?? '').trim();
    if (brand.isNotEmpty && model.isNotEmpty) return '$brand $model';
    if (brand.isNotEmpty) return brand;
    if (model.isNotEmpty) return model;
    final name = (vehicleName ?? '').trim();
    if (name.isNotEmpty) return name;
    return (categoryName ?? '').trim();
  }

  String _buildVehicleShareText({
    required String name,
    String? year,
    required String url,
  }) {
    final nameLine = name.isNotEmpty
        ? '🚛 *$name*'
        : '🚛 ${appL10n.coreShareVehicleLabel}';
    final yearLine = (year != null && year.isNotEmpty)
        ? '\n📅 ${appL10n.coreShareYearLine(year)}'
        : '';

    return '$nameLine$yearLine\n\n${appL10n.coreShareVehicleBody(url)}';
  }
}

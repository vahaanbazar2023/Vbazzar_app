import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../core/network/network_service.dart';
import '../../core/storage/local_storage_service.dart';
import '../../core/storage/storage_keys.dart';
import '../../routes/app_routes.dart';
import '../app_tour/home_tour.dart';

/// The poster shown over Home when the app opens: the newest enabled "Home" flash ad from the admin panel
/// (Advertisements → Flash Ad). Each ad shows once a day on a phone, and only once its picture has loaded, so a slow
/// or missing connection never holds Home up.
class FlashAd {
  final int id;
  final List<String> images;
  final String title;
  final String text;
  final String redirectType;
  final String redirectValue;

  const FlashAd({
    required this.id,
    required this.images,
    required this.title,
    required this.text,
    required this.redirectType,
    required this.redirectValue,
  });

  static const surface = 'Home';
  static bool _checked = false;

  /// Newest ad that has a picture, or null.
  static FlashAd? pick(dynamic body) {
    final rows = body is Map && body['data'] is Map
        ? body['data']['banners']
        : null;
    if (rows is! List) return null;
    FlashAd? best;
    for (final r in rows) {
      if (r is! Map || r['id'] is! int || r['banner'] is! List) continue;
      final images = [
        for (final url in r['banner'])
          if ('$url'.startsWith('http')) '$url',
      ];
      if (images.isEmpty || r['id'] <= (best?.id ?? 0)) continue;
      best = FlashAd(
        id: r['id'],
        images: images,
        title: '${r['title'] ?? ''}',
        text: '${r['free_text'] ?? ''}'.trim(),
        redirectType: '${r['redirect_type'] ?? ''}',
        redirectValue: '${r['redirect_value'] ?? ''}'.trim(),
      );
    }
    return best;
  }

  /// Called by Home once its dashboard has rendered; does its work once per app start. [onOpen] opens the ad's target.
  static Future<void> maybeShow(
    BuildContext context, {
    required void Function(FlashAd ad) onOpen,
  }) async {
    // The first-run tour has Home to itself; the ad waits for the next start.
    if (_checked || !HomeTour.hasSeen) return;
    _checked = true;
    try {
      final res = await NetworkService.to.get<dynamic>(
        '/api/v1/banner-management/user',
        queryParameters: {'surface': surface},
      );
      final ad = pick(res.data);
      final now = DateTime.now();
      final seen = '${now.year}-${now.month}-${now.day}:${ad?.id}';
      if (ad == null ||
          LocalStorageService.to.getString(StorageKeys.flashAdSeen) == seen ||
          !context.mounted) {
        return;
      }
      var loaded = true;
      await precacheImage(
        NetworkImage(ad.images.first),
        context,
        onError: (_, _) => loaded = false,
      ).timeout(const Duration(seconds: 10));
      // The person may have moved on while it loaded: never cover another screen.
      if (!loaded ||
          !context.mounted ||
          Get.currentRoute != AppRoutes.home ||
          !HomeTour.homeInFront(context)) {
        return;
      }
      LocalStorageService.to.setString(StorageKeys.flashAdSeen, seen);
      final open = await showFlashAd(context, ad);
      if (open == true) onOpen(ad);
    } catch (e) {
      debugPrint('Flash ad not shown: $e');
    }
  }
}

/// True when the ad was tapped, null when it was closed or closed by itself.
Future<bool?> showFlashAd(BuildContext context, FlashAd ad) => showDialog<bool>(
  context: context,
  barrierColor: Colors.black.withValues(alpha: 0.8),
  builder: (_) => _FlashAdView(ad),
);

class _FlashAdView extends StatefulWidget {
  final FlashAd ad;
  const _FlashAdView(this.ad);

  @override
  State<_FlashAdView> createState() => _FlashAdViewState();
}

class _FlashAdViewState extends State<_FlashAdView> {
  static const _perImage = Duration(seconds: 5);
  final _pages = PageController();
  Timer? _timer;
  int _page = 0;

  @override
  void initState() {
    super.initState();
    _restart();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _pages.dispose();
    super.dispose();
  }

  void _restart() {
    _timer?.cancel();
    _timer = Timer.periodic(_perImage, (_) => _next());
  }

  /// Next picture, or close after the last one.
  void _next() {
    // Never close by itself under a screen reader, or pop something that opened on top.
    if (MediaQuery.of(context).accessibleNavigation ||
        ModalRoute.of(context)?.isCurrent != true) {
      return;
    }
    if (_page + 1 >= widget.ad.images.length) {
      Navigator.of(context).pop();
    } else {
      _pages.nextPage(
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeInOut,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final ad = widget.ad;
    return Material(
      type: MaterialType.transparency,
      child: SafeArea(
        minimum: EdgeInsets.all(16.w),
        child: Column(
          children: [
            Align(
              alignment: Alignment.centerRight,
              child: IconButton.filled(
                tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
                style: IconButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: Colors.black87,
                ),
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.close_rounded),
              ),
            ),
            SizedBox(height: 10.h),
            Expanded(
              child: PageView(
                controller: _pages,
                onPageChanged: (i) {
                  setState(() => _page = i);
                  _restart();
                },
                children: [
                  for (final url in ad.images)
                    Center(
                      child: Semantics(
                        button: true,
                        label: ad.title,
                        child: GestureDetector(
                          onTap: () => Navigator.of(context).pop(true),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(18.r),
                            child: Image.network(
                              url,
                              fit: BoxFit.contain,
                              excludeFromSemantics: true,
                              errorBuilder: (_, _, _) =>
                                  const SizedBox.shrink(),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            if (ad.images.length > 1)
              Padding(
                padding: EdgeInsets.only(top: 10.h),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (var i = 0; i < ad.images.length; i++)
                      Container(
                        width: i == _page ? 18 : 7,
                        height: 7,
                        margin: const EdgeInsets.symmetric(horizontal: 3),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(
                            alpha: i == _page ? 1 : 0.45,
                          ),
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                  ],
                ),
              ),
            if (ad.text.isNotEmpty)
              Padding(
                padding: EdgeInsets.only(top: 12.h),
                child: Text(
                  ad.text,
                  textAlign: TextAlign.center,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Montserrat',
                    fontSize: 14.sp,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

import 'dart:async';

import 'package:flutter/material.dart';

import '../loaders/app_shimmer.dart';

/// A network image that shows a shimmer while it loads and tries again by itself when the download fails.
///
/// `Image.network` gives up after one failed or timed-out download and stays empty until the screen is rebuilt
/// (on the home screen: until a pull-to-refresh). This retries a few times with a growing pause, and decodes the
/// image at the size it is shown, so a large banner upload doesn't have to be decoded at full resolution.
class RetryingNetworkImage extends StatefulWidget {
  final String url;
  final BoxFit fit;
  final int maxRetries;

  /// Shown after the last retry failed.
  final Widget? failed;

  const RetryingNetworkImage({
    super.key,
    required this.url,
    this.fit = BoxFit.cover,
    this.maxRetries = 3,
    this.failed,
  });

  @override
  State<RetryingNetworkImage> createState() => _RetryingNetworkImageState();
}

class _RetryingNetworkImageState extends State<RetryingNetworkImage> {
  int _attempt = 0;
  bool _retryScheduled = false;
  Timer? _timer;
  ImageProvider? _provider;

  @override
  void didUpdateWidget(covariant RetryingNetworkImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.url != widget.url) {
      _timer?.cancel();
      _attempt = 0;
      _retryScheduled = false;
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _scheduleRetry() {
    if (_retryScheduled || _attempt >= widget.maxRetries) return;
    _retryScheduled = true;
    final pause = Duration(seconds: 1 << _attempt); // 1 s, 2 s, 4 s
    _timer = Timer(pause, () {
      if (!mounted) return;
      _provider?.evict(); // drop the failed download so the next attempt really downloads again
      setState(() {
        _attempt++;
        _retryScheduled = false;
      });
    });
  }

  Widget get _shimmer => const AppShimmer(child: SkeletonBox(height: double.infinity, radius: 0));

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final dpr = MediaQuery.devicePixelRatioOf(context);
        final width = constraints.maxWidth.isFinite ? (constraints.maxWidth * dpr).round() : null;
        final provider = ResizeImage.resizeIfNeeded(width, null, NetworkImage(widget.url));
        _provider = provider;
        return Image(
          key: ValueKey('${widget.url}#$_attempt'),
          image: provider,
          width: double.infinity,
          height: double.infinity,
          fit: widget.fit,
          gaplessPlayback: true,
          frameBuilder: (_, child, frame, wasSynchronouslyLoaded) =>
              wasSynchronouslyLoaded || frame != null ? child : _shimmer,
          errorBuilder: (_, __, ___) {
            if (_attempt < widget.maxRetries) {
              WidgetsBinding.instance.addPostFrameCallback((_) => _scheduleRetry());
              return _shimmer;
            }
            return widget.failed ?? const SizedBox.shrink();
          },
        );
      },
    );
  }
}

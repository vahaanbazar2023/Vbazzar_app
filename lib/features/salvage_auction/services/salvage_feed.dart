import 'dart:async';

import 'package:flutter/widgets.dart';

import '../models/salvage_models.dart';

/// A paged salvage list (vehicles or bids) that keeps itself fresh without jumping: loading, load more, pull to
/// refresh, live polling, and re-reading after a bid or a push.
class SalvageFeed<T> extends ChangeNotifier with WidgetsBindingObserver {
  SalvageFeed({
    required this.fetch,
    required this.idOf,
    this.pollWhen,
    this.dropMissing = false,
  }) {
    WidgetsBinding.instance.addObserver(this);
    _changes.addListener(refreshInPlace);
    if (pollWhen != null) _startPolling();
  }

  final Future<({List<T> items, SalvagePagination pagination})> Function(
    int page,
  )
  fetch;
  final String Function(T) idOf;

  /// Polls while this is true (list on screen, auctions taking bids). Null = no polling.
  final bool Function()? pollWhen;

  /// Items that are gone from a fresh read leave the list (watchlist, wishlist, my bids). Otherwise they stay where
  /// they are until a reload, so an auction list never jumps under the user's finger.
  final bool dropMissing;

  static const pollInterval = Duration(seconds: 10);
  static const _maxPagesInPlace = 3;

  /// Bumped when a bid was placed or a salvage push arrived: every open list re-reads its figures.
  static final _changes = ValueNotifier<int>(0);
  static void notifyChanged() => _changes.value++;

  List<T> items = [];
  bool loading = true;
  bool loadingMore = false;
  Object? error;
  bool started = false;

  int _page = 1;
  bool _hasNext = false;
  bool _disposed = false;
  bool _refreshing = false;
  Timer? _timer;

  /// Bumped by every full load, so a slower older answer never overwrites a newer one.
  int _seq = 0;

  /// Loads page 1. [silent] keeps the current list on screen meanwhile (pull to refresh).
  Future<void> load({bool silent = false}) async {
    started = true;
    final seq = ++_seq;
    loading = !silent;
    loadingMore = false;
    error = null;
    _notify();
    try {
      final res = await fetch(1);
      if (seq != _seq) return;
      items = [...res.items];
      _page = 1;
      _hasNext = res.pagination.hasNext;
    } catch (e) {
      if (seq != _seq) return;
      error = e;
    }
    loading = false;
    _notify();
  }

  /// Next page. A failure keeps the list; scrolling again retries.
  Future<void> loadMore() async {
    if (loading || loadingMore || !_hasNext) return;
    final seq = _seq;
    loadingMore = true;
    _notify();
    try {
      final res = await fetch(_page + 1);
      if (seq != _seq) return;
      final known = items.map(idOf).toSet();
      items = [...items, ...res.items.where((e) => !known.contains(idOf(e)))];
      _page++;
      _hasNext = res.pagination.hasNext;
    } catch (e) {
      debugPrint('⚠️ [SalvageFeed.loadMore] $e');
    }
    if (seq != _seq) return;
    loadingMore = false;
    _notify();
  }

  /// Re-reads the loaded pages and swaps in fresh figures: same order, same scroll position, no loader.
  Future<void> refreshInPlace() async {
    if (_disposed || !started || loading || loadingMore || _refreshing) return;
    _refreshing = true;
    final seq = _seq;
    try {
      final fresh = <T>[];
      var complete = true;
      for (var p = 1; p <= _page; p++) {
        if (p > _maxPagesInPlace) {
          complete = false;
          break;
        }
        final res = await fetch(p);
        fresh.addAll(res.items);
        if (!res.pagination.hasNext) break;
      }
      if (_disposed || seq != _seq || loadingMore) return;
      items = merge(items, fresh, idOf, dropMissing: dropMissing && complete);
      error = null;
      _notify();
    } catch (e) {
      debugPrint('⚠️ [SalvageFeed.refreshInPlace] $e');
    } finally {
      _refreshing = false;
    }
  }

  /// [current] with fresh copies swapped in by id; items only in [fresh] are added when the list was empty or
  /// [dropMissing] (a new bid shows up at its place).
  static List<T> merge<T>(
    List<T> current,
    List<T> fresh,
    String Function(T) idOf, {
    bool dropMissing = false,
  }) {
    if (dropMissing || current.isEmpty) return [...fresh];
    final byId = {for (final e in fresh) idOf(e): e};
    return [for (final e in current) byId[idOf(e)] ?? e];
  }

  void update(String id, T Function(T) change) {
    items = [for (final e in items) idOf(e) == id ? change(e) : e];
    _notify();
  }

  void remove(String id) {
    items = items.where((e) => idOf(e) != id).toList();
    _notify();
  }

  void _startPolling() {
    _timer?.cancel();
    _timer = Timer.periodic(pollInterval, (_) {
      if (pollWhen!()) refreshInPlace();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      if (pollWhen != null) _startPolling();
      refreshInPlace(); // catch up on bids made while the app was in the background
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      _timer?.cancel();
    }
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    _changes.removeListener(refreshInPlace);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
}

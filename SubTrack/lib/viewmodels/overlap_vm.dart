import 'package:flutter/foundation.dart';

import '../data/services/catalog_service.dart';
import '../models/overlap.dart';
import '../models/subscription.dart';

/// Two streaming subscriptions to compare.
class ServicePair {
  final Subscription a;
  final Subscription b;
  const ServicePair(this.a, this.b);
  String get label => '${a.name} + ${b.name}';
}

/// Drives the Content overlap screen (TMDB data, or demo data without a key).
class OverlapViewModel extends ChangeNotifier {
  OverlapViewModel(this._catalog, List<Subscription> streaming, this.region) {
    for (var i = 0; i < streaming.length; i++) {
      for (var j = i + 1; j < streaming.length; j++) {
        pairs.add(ServicePair(streaming[i], streaming[j]));
      }
    }
  }

  final CatalogSource _catalog;
  final String region;
  final List<ServicePair> pairs = [];

  int selected = 0;
  OverlapCounts? counts;
  final List<CatalogTitle> titles = [];
  TitleFilter filter = TitleFilter.all;
  bool loadingCounts = false;
  bool loadingTitles = false;
  bool hasMore = false;
  bool expanded = false;
  String? error;
  int _page = 1;
  int _request = 0;
  bool _disposed = false;

  bool get isDemo => _catalog.isDemo;
  ServicePair? get pair => pairs.isEmpty ? null : pairs[selected];

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  Future<void> select(int index) async {
    selected = index;
    counts = null;
    titles.clear();
    expanded = false;
    _page = 1;
    error = null;
    final req = ++_request;
    final p = pair;
    if (p == null) return;
    loadingCounts = true;
    loadingTitles = true;
    _notify();
    try {
      final results = await Future.wait([
        _catalog.counts(p.a.tmdbProviderId!, p.b.tmdbProviderId!, region),
        _catalog.titlesOnBoth(p.a.tmdbProviderId!, p.b.tmdbProviderId!, region, filter: filter),
      ]);
      if (req != _request) return;
      counts = results[0] as OverlapCounts;
      final t = results[1] as ({List<CatalogTitle> titles, bool hasMore});
      titles.addAll(t.titles);
      hasMore = t.hasMore;
    } catch (e) {
      if (req != _request) return;
      error = 'Could not load catalogue data. Check your internet connection.';
    } finally {
      if (req == _request) {
        loadingCounts = false;
        loadingTitles = false;
        _notify();
      }
    }
  }

  Future<void> cycleFilter() async {
    filter = TitleFilter.values[(filter.index + 1) % TitleFilter.values.length];
    await _reloadTitles();
  }

  Future<void> _reloadTitles() async {
    final p = pair;
    if (p == null) return;
    _page = 1;
    titles.clear();
    loadingTitles = true;
    final req = ++_request;
    _notify();
    try {
      final t = await _catalog.titlesOnBoth(p.a.tmdbProviderId!, p.b.tmdbProviderId!, region, filter: filter);
      if (req != _request) return;
      titles.addAll(t.titles);
      hasMore = t.hasMore;
    } catch (_) {
      if (req == _request) error = 'Could not load titles.';
    } finally {
      if (req == _request) {
        loadingTitles = false;
        _notify();
      }
    }
  }

  /// "See all N titles" → shows more of the list, page by page.
  Future<void> loadMore() async {
    final p = pair;
    if (p == null || loadingTitles) return;
    if (!expanded) {
      expanded = true;
      _notify();
      if (titles.length > 3) return;
    }
    if (!hasMore) return;
    loadingTitles = true;
    _notify();
    final req = _request;
    try {
      final t = await _catalog.titlesOnBoth(p.a.tmdbProviderId!, p.b.tmdbProviderId!, region, page: _page + 1, filter: filter);
      if (req != _request) return;
      _page++;
      titles.addAll(t.titles);
      hasMore = t.hasMore;
    } catch (_) {
      // keep what we have
    } finally {
      loadingTitles = false;
      _notify();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

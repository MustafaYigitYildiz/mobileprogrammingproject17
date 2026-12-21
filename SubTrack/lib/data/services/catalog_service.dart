import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../core/secrets.dart';
import '../../models/overlap.dart';
import 'settings_store.dart';

enum TitleFilter { all, films, series }

/// Which films and series two streaming services have in common.
abstract class CatalogSource {
  bool get isDemo;
  Future<OverlapCounts> counts(int providerA, int providerB, String region);
  Future<({List<CatalogTitle> titles, bool hasMore})> titlesOnBoth(
    int providerA,
    int providerB,
    String region, {
    int page = 1,
    TitleFilter filter = TitleFilter.all,
  });
}

/// Free TMDB API (v3). Streaming availability data comes from JustWatch.
/// `with_watch_providers=8,337` (comma) means "on BOTH services".
class TmdbCatalogService implements CatalogSource {
  TmdbCatalogService(this._settings, {http.Client? client}) : _http = client ?? http.Client();

  final SettingsStore _settings;
  final http.Client _http;

  @override
  bool get isDemo => false;

  bool get _isBearer => Secrets.tmdbApiKey.startsWith('eyJ');

  Future<Map<String, dynamic>> _discover(String type, String providers, String region, {int page = 1}) async {
    final params = <String, String>{
      'watch_region': region,
      'with_watch_providers': providers,
      'with_watch_monetization_types': 'flatrate',
      'sort_by': 'popularity.desc',
      'include_adult': 'false',
      'page': '$page',
      if (!_isBearer) 'api_key': Secrets.tmdbApiKey,
    };
    final uri = Uri.https('api.themoviedb.org', '/3/discover/$type', params);
    final res = await _http
        .get(uri, headers: {'Accept': 'application/json', if (_isBearer) 'Authorization': 'Bearer ${Secrets.tmdbApiKey}'})
        .timeout(const Duration(seconds: 15));
    if (res.statusCode != 200) throw Exception('TMDB error ${res.statusCode}');
    return jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
  }

  Future<int> _total(String providers, String region) async {
    final r = await Future.wait([_discover('movie', providers, region), _discover('tv', providers, region)]);
    return (r[0]['total_results'] as int? ?? 0) + (r[1]['total_results'] as int? ?? 0);
  }

  @override
  Future<OverlapCounts> counts(int a, int b, String region) async {
    final cacheKey = 'overlap_${region}_${a}_$b';
    final cached = _settings.getCache(cacheKey);
    if (cached != null) {
      final m = jsonDecode(cached) as Map<String, dynamic>;
      final age = DateTime.now().millisecondsSinceEpoch - (m['t'] as int);
      if (age < const Duration(days: 7).inMilliseconds) {
        return OverlapCounts(totalA: m['a'] as int, totalB: m['b'] as int, both: m['both'] as int);
      }
    }
    final r = await Future.wait([_total('$a', region), _total('$b', region), _total('$a,$b', region)]);
    _settings.setCache(cacheKey, jsonEncode({'t': DateTime.now().millisecondsSinceEpoch, 'a': r[0], 'b': r[1], 'both': r[2]}));
    return OverlapCounts(totalA: r[0], totalB: r[1], both: r[2]);
  }

  @override
  Future<({List<CatalogTitle> titles, bool hasMore})> titlesOnBoth(
    int a,
    int b,
    String region, {
    int page = 1,
    TitleFilter filter = TitleFilter.all,
  }) async {
    final providers = '$a,$b';
    final types = switch (filter) {
      TitleFilter.films => ['movie'],
      TitleFilter.series => ['tv'],
      TitleFilter.all => ['movie', 'tv'],
    };
    final results = await Future.wait(types.map((t) => _discover(t, providers, region, page: page)));
    final titles = <(double, CatalogTitle)>[];
    var hasMore = false;
    for (var i = 0; i < types.length; i++) {
      final json = results[i];
      final isSeries = types[i] == 'tv';
      hasMore = hasMore || (json['page'] as int? ?? 1) < (json['total_pages'] as int? ?? 1);
      for (final raw in (json['results'] as List? ?? const [])) {
        final m = raw as Map<String, dynamic>;
        final date = (isSeries ? m['first_air_date'] : m['release_date']) as String? ?? '';
        titles.add((
          (m['popularity'] as num?)?.toDouble() ?? 0,
          CatalogTitle(
            id: m['id'] as int,
            title: (isSeries ? m['name'] : m['title']) as String? ?? 'Untitled',
            year: date.length >= 4 ? date.substring(0, 4) : null,
            isSeries: isSeries,
            rating: (m['vote_average'] as num?)?.toDouble() ?? 0,
            posterPath: m['poster_path'] as String?,
          ),
        ));
      }
    }
    titles.sort((x, y) => y.$1.compareTo(x.$1));
    return (titles: titles.map((t) => t.$2).toList(), hasMore: hasMore);
  }
}

/// Used when no TMDB key is configured. Numbers are plausible but made up.
class DemoCatalogService implements CatalogSource {
  @override
  bool get isDemo => true;

  static const _sizes = {8: 6624, 337: 1904, 119: 7120, 350: 268, 11: 1180, 1899: 2510, 531: 2140, 283: 1650, 15: 2900};

  int _size(int id) => _sizes[id] ?? 1500 + (id * 37) % 1500;

  @override
  Future<OverlapCounts> counts(int a, int b, String region) async {
    await Future<void>.delayed(const Duration(milliseconds: 650));
    final sa = _size(a), sb = _size(b);
    final share = 0.06 + ((a * 13 + b * 7) % 10) / 100; // 6%..15%
    final both = ((sa < sb ? sa : sb) * share).round();
    return OverlapCounts(totalA: sa, totalB: sb, both: both);
  }

  static const _first = [
    'The Quiet',
    'Northern',
    'Paper',
    'Silver',
    'Last',
    'Hidden',
    'Midnight',
    'Broken',
    'Golden',
    'Distant',
    'Wild',
    'Lost',
  ];
  static const _second = [
    'Harbour',
    'Lights',
    'Planets',
    'Coast',
    'Signal',
    'Kingdom',
    'Garden',
    'River',
    'Season',
    'Echoes',
    'Frontier',
    'Letters',
  ];

  @override
  Future<({List<CatalogTitle> titles, bool hasMore})> titlesOnBoth(
    int a,
    int b,
    String region, {
    int page = 1,
    TitleFilter filter = TitleFilter.all,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 450));
    final list = <CatalogTitle>[];
    for (var i = 0; list.length < 20; i++) {
      final n = (page - 1) * 40 + i + a + b;
      final series = n % 3 == 1;
      if (filter == TitleFilter.films && series) continue;
      if (filter == TitleFilter.series && !series) continue;
      list.add(
        CatalogTitle(
          id: n,
          title: '${_first[n % _first.length]} ${_second[(n * 5) % _second.length]}',
          year: series ? '${2016 + n % 7}–${2020 + n % 5}' : '${2012 + n % 13}',
          isSeries: series,
          rating: 6.2 + (n * 7 % 25) / 10,
        ),
      );
    }
    return (titles: list, hasMore: page < 4);
  }
}

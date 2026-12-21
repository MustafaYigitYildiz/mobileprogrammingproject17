/// A film or series from the TMDB catalogue.
class CatalogTitle {
  final int id;
  final String title;
  final String? year;
  final bool isSeries;
  final double rating;
  final String? posterPath;

  const CatalogTitle({required this.id, required this.title, this.year, required this.isSeries, required this.rating, this.posterPath});

  String? get posterUrl => posterPath == null ? null : 'https://image.tmdb.org/t/p/w154$posterPath';
}

/// Catalogue sizes of two streaming services and how many titles they share.
class OverlapCounts {
  final int totalA;
  final int totalB;
  final int both;

  const OverlapCounts({required this.totalA, required this.totalB, required this.both});

  int get onlyA => (totalA - both).clamp(0, totalA);
  int get onlyB => (totalB - both).clamp(0, totalB);

  /// Share of the smaller catalogue that is also on the other service (0..1).
  double get shareOfSmaller {
    final smaller = totalA < totalB ? totalA : totalB;
    return smaller == 0 ? 0 : both / smaller;
  }

  bool get aIsSmaller => totalA <= totalB;
}

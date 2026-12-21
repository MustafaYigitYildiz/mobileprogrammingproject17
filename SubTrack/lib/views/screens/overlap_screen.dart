import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/feedback.dart';
import '../../core/formatters.dart';
import '../../core/theme.dart';
import '../../data/services/catalog_service.dart';
import '../../models/overlap.dart';
import '../../viewmodels/overlap_vm.dart';
import '../../viewmodels/subscription_list_vm.dart';
import '../widgets/common.dart';

const _colorA = Color(0xFF9333EA);
const _colorB = Color(0xFF2563EB);

const _countryNames = {
  'TR': 'Türkiye',
  'US': 'United States',
  'GB': 'United Kingdom',
  'DE': 'Germany',
  'FR': 'France',
  'NL': 'Netherlands',
  'ES': 'Spain',
  'IT': 'Italy',
  'CA': 'Canada',
  'AU': 'Australia',
  'IN': 'India',
  'BR': 'Brazil',
  'JP': 'Japan',
};

/// 10 · Content overlap: films and series available on two of your services.
class OverlapScreen extends StatefulWidget {
  const OverlapScreen({super.key, this.categoryId});

  final String? categoryId;

  @override
  State<OverlapScreen> createState() => _OverlapScreenState();
}

class _OverlapScreenState extends State<OverlapScreen> {
  late final OverlapViewModel _vm;

  @override
  void initState() {
    super.initState();
    final list = context.read<SubscriptionListViewModel>();
    final streaming = list.active.where((s) => s.tmdbProviderId != null).toList()
      ..sort((a, b) {
        // services from the category we came from first, then by price
        final ac = a.categoryId == widget.categoryId ? 0 : 1, bc = b.categoryId == widget.categoryId ? 0 : 1;
        return ac != bc ? ac.compareTo(bc) : list.monthlyInDisplay(b).compareTo(list.monthlyInDisplay(a));
      });
    _vm = OverlapViewModel(context.read<CatalogSource>(), streaming, deviceRegion());
    _vm.select(0);
  }

  @override
  void dispose() {
    _vm.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Scaffold(
      body: SafeArea(
        child: ListenableBuilder(
          listenable: _vm,
          builder: (context, _) {
            final pair = _vm.pair;
            return Column(
              children: [
                const ScreenHeader(title: 'Content overlap'),
                Expanded(
                  child: pair == null
                      ? Center(child: Text('Add at least two streaming services to compare.', style: AppText.body(c.text3)))
                      : ListView(
                          padding: const EdgeInsets.only(bottom: 24),
                          children: [
                            Padding(
                              padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                              child: Text(
                                'Films and series available on more than one of your services · Region: ${_countryNames[_vm.region] ?? _vm.region}',
                                style: AppText.small(c.text2),
                              ),
                            ),
                            SizedBox(
                              height: 32,
                              child: ListView.separated(
                                scrollDirection: Axis.horizontal,
                                padding: const EdgeInsets.symmetric(horizontal: 16),
                                itemCount: _vm.pairs.length,
                                separatorBuilder: (_, _) => const SizedBox(width: 8),
                                itemBuilder: (_, i) =>
                                    AppChip(label: _vm.pairs[i].label, selected: i == _vm.selected, onTap: () => _vm.select(i)),
                              ),
                            ),
                            const SizedBox(height: 16),
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 16),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  _VennCard(pair: pair, counts: _vm.counts),
                                  const SizedBox(height: 14),
                                  if (_vm.error != null)
                                    _InsightCard(title: 'Could not load data', text: _vm.error!, error: true)
                                  else if (_vm.counts != null)
                                    _insight(pair, _vm.counts!),
                                  const SizedBox(height: 24),
                                  SectionLabel(
                                    'Available on both · ${_vm.counts == null ? '…' : formatCount(_vm.counts!.both)}',
                                    trailing: InkWell(
                                      enableFeedback: false,
                                      onTap: () {
                                        Sfx.tap();
                                        _vm.cycleFilter();
                                      },
                                      child: Text(switch (_vm.filter) {
                                        TitleFilter.all => 'Films · Series',
                                        TitleFilter.films => 'Films only',
                                        TitleFilter.series => 'Series only',
                                      }, style: AppText.label(c.link, w: FontWeight.w600)),
                                    ),
                                  ),
                                  ..._titles(pair),
                                  const SizedBox(height: 16),
                                  if (_vm.counts != null && _vm.titles.isNotEmpty && (!_vm.expanded || _vm.hasMore))
                                    Padding(
                                      padding: const EdgeInsets.symmetric(horizontal: 8),
                                      child: _vm.loadingTitles && _vm.expanded
                                          ? const Center(
                                              child: Padding(padding: EdgeInsets.all(12), child: CircularProgressIndicator()),
                                            )
                                          : OutlineButtonX(
                                              label: _vm.expanded ? 'Load more titles' : 'See all ${formatCount(_vm.counts!.both)} titles',
                                              onPressed: _vm.loadMore,
                                            ),
                                    ),
                                  const SizedBox(height: 18),
                                  Text(
                                    _vm.isDemo
                                        ? 'Demo data · add a free TMDB key to see real catalogues'
                                        : 'Catalogue data: TMDB · Streaming availability: JustWatch',
                                    textAlign: TextAlign.center,
                                    style: AppText.label(c.text3, w: FontWeight.w400).copyWith(fontSize: 10.5),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _insight(ServicePair pair, OverlapCounts counts) {
    final list = context.read<SubscriptionListViewModel>();
    final smaller = counts.aIsSmaller ? pair.a : pair.b;
    final bigger = counts.aIsSmaller ? pair.b : pair.a;
    final pct = (counts.shareOfSmaller * 100).round();
    final price = smaller.isFree
        ? ''
        : ' (${formatMoney(smaller.price!, smaller.currency)}${smaller.cycle.perLabel.replaceAll(' ', '').replaceAll('/month', '/mo')})';
    final saving = smaller.isFree ? '' : formatMoney(list.monthlyInDisplay(smaller), list.displayCurrency);
    final String text;
    if (pct < 20) {
      text = 'Low overlap: these services mostly offer different titles. Check what you watch before cancelling one$price.';
    } else if (pct < 50) {
      text = 'Some overlap: about ${formatCount(counts.both)} titles are on both. If you mostly watch those, one service may be enough.';
    } else {
      text = 'High overlap: most of ${smaller.name} is also on ${bigger.name}. Cancelling ${smaller.name} would save $saving a month.';
    }
    return _InsightCard(title: '$pct% of ${smaller.name} is also on ${bigger.name}', text: text);
  }

  List<Widget> _titles(ServicePair pair) {
    if (_vm.loadingTitles && _vm.titles.isEmpty) {
      return List.generate(3, (_) => const _TitleSkeleton());
    }
    if (_vm.titles.isEmpty) {
      return [
        Padding(
          padding: const EdgeInsets.all(16),
          child: Text('No shared titles found.', style: AppText.body(context.colors.text3)),
        ),
      ];
    }
    final shown = _vm.expanded ? _vm.titles : _vm.titles.take(3);
    return [for (final t in shown) _TitleRow(title: t, a: pair.a.name, b: pair.b.name)];
  }
}

class _VennCard extends StatelessWidget {
  const _VennCard({required this.pair, required this.counts});

  final ServicePair pair;
  final OverlapCounts? counts;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    Widget number(String n, String label, {bool big = false}) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        counts == null
            ? const Skeleton(width: 44, height: 16)
            : Text(n, style: AppText.price(big ? c.primaryDark : c.text, size: big ? 20 : 16)),
        const SizedBox(height: 2),
        Text(label, style: AppText.label(big ? c.primaryDark : c.text2, w: big ? FontWeight.w600 : FontWeight.w500).copyWith(fontSize: 11)),
      ],
    );
    return AppCard(
      padding: const EdgeInsets.fromLTRB(12, 16, 12, 12),
      child: Column(
        children: [
          SizedBox(
            height: 132,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Transform.translate(offset: const Offset(-38, 0), child: _circle(_colorA)),
                Transform.translate(offset: const Offset(38, 0), child: _circle(_colorB)),
                Transform.translate(offset: const Offset(-68, 0), child: number(counts == null ? '' : formatCount(counts!.onlyA), 'only')),
                number(counts == null ? '' : formatCount(counts!.both), 'on both', big: true),
                Transform.translate(offset: const Offset(68, 0), child: number(counts == null ? '' : formatCount(counts!.onlyB), 'only')),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              ServiceAvatar(name: pair.a.name, color: _colorA, size: 22),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  '${pair.a.name}${counts == null ? '' : ' · ${formatCount(counts!.totalA)} titles'}',
                  style: AppText.label(c.text2),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Flexible(
                child: Text(
                  '${pair.b.name}${counts == null ? '' : ' · ${formatCount(counts!.totalB)}'}',
                  style: AppText.label(c.text2),
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.end,
                ),
              ),
              const SizedBox(width: 6),
              ServiceAvatar(name: pair.b.name, color: _colorB, size: 22),
            ],
          ),
        ],
      ),
    );
  }

  Widget _circle(Color color) => Container(
    width: 128,
    height: 128,
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.14),
      shape: BoxShape.circle,
      border: Border.all(color: color, width: 2),
    ),
  );
}

class _InsightCard extends StatelessWidget {
  const _InsightCard({required this.title, required this.text, this.error = false});

  final String title;
  final String text;
  final bool error;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 14, 16, 14),
      decoration: BoxDecoration(color: error ? c.redLight : c.primaryLight, borderRadius: BorderRadius.circular(16)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(error ? Icons.wifi_off_rounded : Icons.info_outline_rounded, color: error ? c.red : c.link, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: AppText.body(error ? c.red : c.primaryDark, w: FontWeight.w700)),
                const SizedBox(height: 4),
                Text(text, style: AppText.label(c.text2, w: FontWeight.w400).copyWith(height: 1.45)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TitleRow extends StatelessWidget {
  const _TitleRow({required this.title, required this.a, required this.b});

  final CatalogTitle title;
  final String a, b;

  static const _posterColors = [
    Color(0xFF0F766E),
    Color(0xFFB45309),
    Color(0xFF4F46E5),
    Color(0xFFBE185D),
    Color(0xFF0369A1),
    Color(0xFF15803D),
  ];

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final placeholder = Container(
      color: _posterColors[title.id % _posterColors.length],
      alignment: Alignment.bottomCenter,
      padding: const EdgeInsets.only(bottom: 8),
      child: Container(width: 18, height: 3, color: Colors.white.withValues(alpha: 0.7)),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: AppCard(
        radius: 14,
        padding: const EdgeInsets.fromLTRB(12, 7, 12, 7),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(5),
              child: SizedBox(
                width: 30,
                height: 40,
                child: title.posterUrl == null
                    ? placeholder
                    : Image.network(title.posterUrl!, fit: BoxFit.cover, errorBuilder: (_, _, _) => placeholder),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title.title,
                    style: AppText.body(c.text, w: FontWeight.w600),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    [
                      if (title.year != null) title.year!,
                      title.isSeries ? 'Series' : 'Film',
                      if (title.rating > 0) '★ ${title.rating.toStringAsFixed(1)}',
                    ].join(' · '),
                    style: AppText.label(c.text2, w: FontWeight.w400),
                  ),
                ],
              ),
            ),
            ServiceAvatar(name: a, color: _colorA, size: 22),
            const SizedBox(width: 4),
            ServiceAvatar(name: b, color: _colorB, size: 22),
          ],
        ),
      ),
    );
  }
}

class _TitleSkeleton extends StatelessWidget {
  const _TitleSkeleton();

  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.only(bottom: 8),
    child: AppCard(
      radius: 14,
      padding: EdgeInsets.fromLTRB(12, 7, 12, 7),
      child: Row(
        children: [
          Skeleton(width: 30, height: 40, radius: 5),
          SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [Skeleton(width: 140, height: 10), SizedBox(height: 8), Skeleton(width: 90, height: 8)],
          ),
        ],
      ),
    ),
  );
}

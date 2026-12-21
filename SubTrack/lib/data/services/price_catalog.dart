import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../core/secrets.dart';
import '../../models/billing_cycle.dart';
import 'settings_store.dart';

/// One plan of a service, e.g. Netflix "Standart" 389,99 TL / month.
class CatalogPlan {
  final String name;
  final double price;
  final BillingCycle cycle;

  /// Words in an email that identify this plan ("standard", "standart").
  final List<String> aliases;

  /// Older price still charged to existing members; only used to recognise
  /// the plan, never shown as the current price.
  final List<double> legacyPrices;

  const CatalogPlan(this.name, this.price, {this.cycle = BillingCycle.monthly, this.aliases = const [], this.legacyPrices = const []});

  Map<String, Object?> toJson() => {'name': name, 'price': price, 'cycle': cycle.name, 'aliases': aliases, 'legacy': legacyPrices};

  factory CatalogPlan.fromJson(Map<String, dynamic> j) => CatalogPlan(
    j['name'] as String,
    (j['price'] as num).toDouble(),
    cycle: BillingCycle.fromName(j['cycle'] as String?),
    aliases: (j['aliases'] as List? ?? const []).cast<String>(),
    legacyPrices: (j['legacy'] as List? ?? const []).map((e) => (e as num).toDouble()).toList(),
  );
}

class CatalogEntry {
  final String service;
  final List<CatalogPlan> plans;

  /// Plan used when the email does not say which plan it is. Null when the
  /// plans are too different to guess (then the email price is kept).
  final String? defaultPlan;

  const CatalogEntry(this.service, this.plans, {this.defaultPlan});

  factory CatalogEntry.fromJson(Map<String, dynamic> j) => CatalogEntry(
    j['service'] as String,
    (j['plans'] as List).map((p) => CatalogPlan.fromJson(p as Map<String, dynamic>)).toList(),
    defaultPlan: j['default'] as String?,
  );
}

/// The price SubTrack shows for a detected subscription.
class ResolvedPrice {
  final double price;
  final String currency;
  final BillingCycle cycle;
  final String plan;

  /// Shown under the price on the detail screen.
  final String note;

  const ResolvedPrice(this.price, this.currency, this.cycle, this.plan, this.note);
}

/// Current list prices in Türkiye for well-known subscriptions.
///
/// Emails often contain other amounts (shop orders, campaign prices, old
/// prices), so for these services SubTrack shows the official current price of
/// the plan instead of the number found in an email. Prices were checked in
/// December 2026; they can be updated without a new APK by hosting a JSON
/// file and setting [Secrets.priceCatalogUrl] (see SETUP.md).
class PriceCatalog {
  PriceCatalog._();

  static const builtInUpdated = 'Aralık 2026';
  static String updated = builtInUpdated;

  static List<CatalogEntry> _entries = builtIn;

  static const builtIn = <CatalogEntry>[
    CatalogEntry('Amazon Prime', [
      // Price rise to 99,90 TL on 8 Dec 2026 (existing members: 69,90 TL until 8 Jan 2027).
      CatalogPlan('Prime', 99.90, aliases: ['prime'], legacyPrices: [69.90, 39.00, 7.90]),
    ], defaultPlan: 'Prime'),
    CatalogEntry('Hepsiburada Premium', [
      CatalogPlan('Aylık', 69.90, aliases: ['aylık', 'monthly'], legacyPrices: [49.90]),
      CatalogPlan('Yıllık', 539.00, cycle: BillingCycle.yearly, aliases: ['yıllık', 'annual', 'yearly'], legacyPrices: [538.00, 360.00]),
    ], defaultPlan: 'Aylık'),
    CatalogEntry('Trendyol Plus', [
      CatalogPlan('Aylık', 75.00, aliases: ['plus']),
    ], defaultPlan: 'Aylık'),
    CatalogEntry('Netflix', [
      CatalogPlan('Temel', 259.99, aliases: ['temel', 'basic'], legacyPrices: [189.99]),
      CatalogPlan('Standart', 389.99, aliases: ['standart', 'standard'], legacyPrices: [289.99]),
      CatalogPlan('Özel', 499.99, aliases: ['özel', 'premium'], legacyPrices: [379.99]),
    ], defaultPlan: 'Standart'),
    CatalogEntry('Spotify Premium', [
      CatalogPlan('Bireysel', 115.00, aliases: ['bireysel', 'individual'], legacyPrices: [99.00]),
      CatalogPlan('Öğrenci', 60.00, aliases: ['öğrenci', 'student'], legacyPrices: [55.00]),
      CatalogPlan('Duo', 159.00, aliases: ['duo'], legacyPrices: [135.00]),
      CatalogPlan('Aile', 199.00, aliases: ['aile', 'family'], legacyPrices: [165.00]),
    ], defaultPlan: 'Bireysel'),
    CatalogEntry('YouTube Premium', [
      CatalogPlan('Bireysel', 119.99, aliases: ['bireysel', 'individual'], legacyPrices: [79.99]),
      CatalogPlan('Aile', 239.99, aliases: ['aile', 'family'], legacyPrices: [159.99]),
      CatalogPlan('Öğrenci', 79.99, aliases: ['öğrenci', 'student'], legacyPrices: [52.99]),
      CatalogPlan('Lite', 79.99, aliases: ['lite']),
      CatalogPlan('Yıllık', 1199.99, cycle: BillingCycle.yearly, aliases: ['yıllık', 'annual']),
    ], defaultPlan: 'Bireysel'),
    CatalogEntry('Disney+', [
      CatalogPlan('Reklamlı', 249.90, aliases: ['reklamlı', 'with ads', 'basic']),
      CatalogPlan('Reklamsız', 449.90, aliases: ['reklamsız', 'standard', 'standart', 'premium']),
      CatalogPlan('Reklamlı yıllık', 2499.00, cycle: BillingCycle.yearly, aliases: ['reklamlı yıllık']),
      CatalogPlan('Reklamsız yıllık', 4499.00, cycle: BillingCycle.yearly, aliases: ['yıllık', 'annual']),
    ], defaultPlan: 'Reklamsız'),
    CatalogEntry('HBO Max', [
      CatalogPlan('Reklamlı Temel', 199.90, aliases: ['reklamlı', 'with ads', 'basic']),
      CatalogPlan('Standart', 259.90, aliases: ['standart', 'standard'], legacyPrices: [229.90]),
      CatalogPlan('Özel', 349.90, aliases: ['özel', 'premium', 'ultimate'], legacyPrices: [299.90]),
    ], defaultPlan: 'Standart'),
    CatalogEntry('iCloud+', [
      CatalogPlan('50 GB', 49.99, aliases: ['50 gb', '50gb'], legacyPrices: [39.99]),
      CatalogPlan('200 GB', 169.99, aliases: ['200 gb', '200gb'], legacyPrices: [129.99]),
      CatalogPlan('2 TB', 549.99, aliases: ['2 tb', '2tb'], legacyPrices: [399.99]),
    ]),
    CatalogEntry('Apple Music', [
      CatalogPlan('Bireysel', 89.99, aliases: ['bireysel', 'individual'], legacyPrices: [59.99]),
      CatalogPlan('Öğrenci', 49.99, aliases: ['öğrenci', 'student']),
      CatalogPlan('Aile', 149.99, aliases: ['aile', 'family'], legacyPrices: [99.99]),
    ], defaultPlan: 'Bireysel'),
    CatalogEntry('Google One', [
      CatalogPlan('2 TB', 359.99, aliases: ['2 tb', '2tb', 'ai plus'], legacyPrices: [204.99]),
    ]),
    CatalogEntry('Xbox Game Pass', [
      CatalogPlan('Essential', 269, aliases: ['essential', 'core']),
      CatalogPlan('Premium', 409, aliases: ['premium', 'standard']),
      CatalogPlan('PC Game Pass', 419, aliases: ['pc game pass', 'pc']),
      CatalogPlan('Ultimate', 529, aliases: ['ultimate']),
    ]),
    CatalogEntry('TOD', [
      CatalogPlan('Eğlence', 129, aliases: ['eğlence']),
    ], defaultPlan: 'Eğlence'),
    CatalogEntry('Tabii', [
      CatalogPlan('Premium', 99, aliases: ['premium']),
    ], defaultPlan: 'Premium'),
  ];

  static CatalogEntry? entryFor(String service) {
    final s = service.toLowerCase();
    for (final e in _entries) {
      if (e.service.toLowerCase() == s) return e;
    }
    return null;
  }

  /// Picks the current Türkiye price for [service].
  ///
  /// 1. If the email names a plan (e.g. "Standart"), that plan's price.
  /// 2. If the email amount equals a current or older price of a plan, that plan.
  /// 3. Otherwise the service's usual plan; null when there is none.
  static ResolvedPrice? resolve(String service, {String? planText, double? emailPrice, String? emailCurrency}) {
    final e = entryFor(service);
    if (e == null) return null;
    // Only for Turkish-lira billing: a $ or € receipt is a different market.
    if (emailCurrency != null && emailCurrency != 'TRY' && emailPrice != null) return null;

    CatalogPlan? plan;
    final text = (planText ?? '').toLowerCase();
    if (text.isNotEmpty) {
      for (final p in e.plans) {
        // Unicode-aware word match ("özel", "öğrenci" have non-ASCII letters).
        if (p.aliases.any((a) => RegExp('(?<![\\p{L}\\d])${RegExp.escape(a)}(?![\\p{L}\\d])', unicode: true).hasMatch(text))) {
          plan = p;
          break;
        }
      }
    }
    if (plan == null && emailPrice != null) {
      bool near(double a, double b) => (a - b).abs() <= b * 0.03;
      for (final p in e.plans) {
        if (near(emailPrice, p.price) || p.legacyPrices.any((l) => near(emailPrice, l))) {
          plan = p;
          break;
        }
      }
    }
    if (plan == null && e.defaultPlan != null) {
      plan = e.plans.firstWhere((p) => p.name == e.defaultPlan, orElse: () => e.plans.first);
    }
    if (plan == null) return null;
    return ResolvedPrice(plan.price, 'TRY', plan.cycle, plan.name, 'Current Türkiye price · ${plan.name} plan · $updated');
  }

  /// Optional: newer prices from a JSON file you host (e.g. on GitHub).
  /// Format: {"updated": "Ocak 2027", "services": [{"service": "Netflix",
  /// "default": "Standart", "plans": [{"name": "Standart", "price": 389.99,
  /// "cycle": "monthly", "aliases": ["standart"]}]}]}
  static Future<void> refresh(SettingsStore settings) async {
    final cached = settings.getCache('price_catalog');
    if (cached != null) _apply(cached);
    final url = Secrets.priceCatalogUrl;
    if (url.isEmpty) return;
    try {
      final res = await http.get(Uri.parse(url)).timeout(const Duration(seconds: 8));
      if (res.statusCode == 200 && _apply(utf8.decode(res.bodyBytes))) {
        settings.setCache('price_catalog', utf8.decode(res.bodyBytes));
      }
    } catch (_) {
      // keep the built-in / cached prices
    }
  }

  static bool _apply(String raw) {
    try {
      final j = jsonDecode(raw) as Map<String, dynamic>;
      final list = (j['services'] as List).map((s) => CatalogEntry.fromJson(s as Map<String, dynamic>)).toList();
      if (list.isEmpty) return false;
      // Remote entries replace built-in ones with the same name.
      final names = list.map((e) => e.service.toLowerCase()).toSet();
      _entries = [...list, ...builtIn.where((e) => !names.contains(e.service.toLowerCase()))];
      updated = j['updated'] as String? ?? builtInUpdated;
      return true;
    } catch (_) {
      return false;
    }
  }
}

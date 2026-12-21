import '../../models/billing_cycle.dart';
import '../../models/category.dart';
import '../../models/email_models.dart';
import '../../models/subscription.dart';
import 'known_services.dart';

/// Turns a billing email into a [SubscriptionCandidate], or returns null when
/// the email is not about a subscription (newsletters, one-off orders, ...).
///
/// Works with English and Turkish emails. Everything runs on the phone.
abstract class ReceiptParser {
  SubscriptionCandidate? parse(EmailMessage m);
}

class RuleBasedReceiptParser implements ReceiptParser {
  const RuleBasedReceiptParser();

  static final _billingWords = RegExp(
    r'receipt|invoice|payment|subscription|renew|billing|charged|membership|your plan|free plan|free trial|trial|'
    r'makbuz|fatura|ödeme|odeme|abonelik|yenilen|üyelik|uyelik|tahsil',
    caseSensitive: false,
  );
  static final _subscriptionWords = RegExp(
    r'subscription|renew|membership|monthly|annual|yearly|per month|/mo|plan|trial|'
    r'abonelik|yenilen|üyelik|aylık|yıllık|paket',
    caseSensitive: false,
  );
  static final _freeWords = RegExp(
    r'free trial|free plan|free version|basic plan is free|ücretsiz|deneme süresi|trial (has )?start',
    caseSensitive: false,
  );
  static final _yearlyWords = RegExp(r'annual|yearly|per year|/ ?yr\b|/ ?year|12 months|yıllık|yillik', caseSensitive: false);
  static final _weeklyWords = RegExp(r'weekly|per week|/ ?wk\b|/ ?week|haftalık|haftalik', caseSensitive: false);
  static final _amountKeywords = RegExp(
    r'total|amount|charged|price|paid|you will be charged|toplam|tutar|ücret|ucret|fiyat',
    caseSensitive: false,
  );

  /// Words that show money actually moved (not just a plan being mentioned).
  static final _paymentEvidence = RegExp(
    r'receipt|invoice|payment|paid|charged|billed|billing statement|order total|amount due|renewed|has been renewed|'
    r'makbuz|fatura|ödeme|ödendi|ödemeniz|ödemen|tahsil|yenilendi|yenilenmiştir|hesabınızdan|kartınızdan|kartından|'
    r'çekildi|ücretiniz alındı|ücretin alındı',
    caseSensitive: false,
  );

  static bool hasPaymentEvidence(String text) => _paymentEvidence.hasMatch(text);

  static final _renewKeywords = RegExp(
    r'renew|next billing|next payment|next charge|billing date|will be charged on|next bill|'
    r'yenilen|sonraki ödeme|sonraki fatura|bir sonraki',
    caseSensitive: false,
  );

  /// Shop / delivery emails. Never subscriptions unless the subject also
  /// talks about a membership.
  static final _orderSubject = RegExp(
    r'order|sipari[şs]|kargo|shipped|shipping|dispatched|delivered|delivery|teslim|iade|refund|return|'
    r'your package|paketiniz|ürün|urun|sepet|cart|item|purchase of|satın al|yemek|kurye|courier|yolculuk|your trip|ride with',
    caseSensitive: false,
  );
  static final _membershipSubject = RegExp(
    r'subscription|membership|üyelik|üyeliğ|uyelik|abonelik|aboneliğ|renew|yenilen|yenileme|trial|deneme|your plan|planınız',
    caseSensitive: false,
  );

  /// Shops, marketplaces and food / grocery delivery: their emails are
  /// orders, never subscriptions (memberships such as Amazon Prime or
  /// Trendyol Plus are recognised separately as known services).
  static const _marketplaces = [
    'amazon.',
    'trendyol',
    'hepsiburada',
    'n11.',
    'ebay.',
    'aliexpress',
    'temu.',
    'etsy.',
    'ciceksepeti',
    'pazarama',
    'yemeksepeti',
    'getir',
    'migros',
    'a101',
    'carrefoursa',
    'istegelsin',
    'banabi',
    'ubereats',
    'uber.com',
    'bolt.eu',
    'glovo',
    'deliveroo',
    'doordash',
    'wolt.',
    'zara.',
    'hm.com',
    'lcwaikiki',
    'defacto',
    'boyner',
    'mediamarkt',
    'teknosa',
    'shein',
    'decathlon',
    'ikea.',
  ];

  /// True for order / delivery emails (used to clean up older scans too).
  static final _promoSubject = RegExp(
    r'kampanya|indirim|fırsat|firsat|teklif|%\s?\d+|\d+\s?%|ücretsiz dene|hemen abone|abone ol|üye ol|kaçırma|son gün|sınırlı|'
    r'hediye|kazan|yükselt|keşfet|yeni özellik|tanıştır|avantaj|offer|deal|discount|save \d|% off|free for|try .*free|'
    r'upgrade|limited time|special|introducing|discover|don.t miss|last chance|get \d+',
    caseSensitive: false,
  );
  static final _receiptSubject = RegExp(
    r'makbuz|fatura|ödemeniz|ödeme alındı|ödemen|tahsil|yenilendi|yenilenmiştir|receipt|invoice|payment received|'
    r'payment confirmation|was charged|renewed|üyeliğin(iz)? başladı|aboneliğin(iz)? başladı|welcome to|free trial has started',
    caseSensitive: false,
  );
  static final _unsubscribe = RegExp(
    r'unsubscribe|abonelikten çık|e-posta almak istemiyorsanız|listeden çık|aboneliği iptal et',
    caseSensitive: false,
  );
  static final _chargedNearTop = RegExp(r'charged|tahsil edil|ödemeniz alındı|total|toplam|tutar', caseSensitive: false);

  /// Advertising / campaign email ("Google One ile 2 TB: aylık 37,99 TL'den…").
  static bool isPromotion(String subject, String body) {
    if (_receiptSubject.hasMatch(subject)) return false;
    if (_promoSubject.hasMatch(subject)) return true;
    final head = body.length > 800 ? body.substring(0, 800) : body;
    return _unsubscribe.hasMatch(body) && !_receiptSubject.hasMatch(head) && !_chargedNearTop.hasMatch(head);
  }

  static final _cancelWords = RegExp(
    r'iptal edildi|iptal ettin|iptal ettiniz|iptal talebin|sona erdi|sona erecek|sonlandırıldı|sonlandı|yenilenmeyecek|'
    r'üyeliğin bitti|cancelled|canceled|cancellation|has ended|have ended|will end|ends on|won.t renew|will not renew|'
    r'sorry to see you go|membership ended|subscription ended',
    caseSensitive: false,
  );

  /// "Premium üyeliğin iptal edildi", "Your subscription has been cancelled".
  static bool isCancellation(String subject, String body) {
    if (RegExp(r'trial|deneme', caseSensitive: false).hasMatch(subject)) return false;
    if (_cancelWords.hasMatch(subject)) return true;
    // A receipt that merely mentions a cancellation policy is still a receipt.
    if (_receiptSubject.hasMatch(subject)) return false;
    final head = body.length > 600 ? body.substring(0, 600) : body;
    return RegExp(r'subscription|membership|üyelik|abonelik', caseSensitive: false).hasMatch(subject) && _cancelWords.hasMatch(head);
  }

  static bool isOrderSubject(String subject) => _orderSubject.hasMatch(subject) && !_membershipSubject.hasMatch(subject);
  static final _productNearby = RegExp(
    r'ürün|urun|item|product|sipari[şs]|order total|subtotal|ara toplam|kargo|shipping|teslimat|adet|qty|quantity',
    caseSensitive: false,
  );
  static final _membershipNearby = RegExp(
    r'prime|üyelik|üyeliğ|uyelik|membership|abonelik|aboneliğ|subscription|plan|aylık|monthly|yıllık|annual|renew|yenilen',
    caseSensitive: false,
  );

  static final _planRegex = RegExp(
    r'\b(Premium|Standard|Basic|Family|Duo|Individual|Student|Plus|Pro|Ultimate|Essential|Standart|Aile|Öğrenci)\b(\s+(plan|membership|tier|üyelik|paket))?',
    caseSensitive: false,
  );

  // number like 1.234,56 / 1,234.56 / 149,99 / 15.49 / 59
  static const _num = r'(\d{1,3}(?:[.,\s]\d{3})+(?:[.,]\d{1,2})?|\d+(?:[.,]\d{1,2})?)';
  static final _amountPatterns = <RegExp>[
    RegExp(r'([$€£₺])\s?' + _num),
    RegExp(r'\b(USD|EUR|GBP|TRY|TL)\s?' + _num, caseSensitive: false),
    RegExp(_num + r'\s?(₺|TL\b|TRY\b|USD\b|EUR\b|€|\$|GBP\b|£)', caseSensitive: false),
  ];

  @override
  SubscriptionCandidate? parse(EmailMessage m) {
    final subject = m.subject;
    final body = m.body.length > 6000 ? m.body.substring(0, 6000) : m.body;
    final text = '$subject\n$body';

    // Product orders and deliveries are not subscriptions.
    if (isOrderSubject(subject)) return null;

    final known = findKnownService(m.fromDomain, m.fromName, subject, body);
    if (known == null && _marketplaces.any((d) => m.fromDomain.contains(d))) return null;

    // "Your membership was cancelled" → the scan removes it from the list.
    if (isCancellation(subject, body) && (known != null || _subscriptionWords.hasMatch(subject))) {
      final name = known?.name ?? _nameFromSender(m);
      return SubscriptionCandidate(
        serviceKey: serviceKeyFor(name),
        name: name,
        currency: 'TRY',
        cycle: BillingCycle.monthly,
        categoryId: known?.categoryId ?? Category.other,
        senderEmail: m.fromEmail,
        messageId: m.id,
        emailDate: m.date,
        subject: subject,
        isCancellation: true,
      );
    }
    // Advertising ("37,99 TL'den başlayan fiyatlarla…") is not a subscription.
    if (isPromotion(subject, body)) return null;
    if (!_billingWords.hasMatch(text)) return null;

    final amount = findAmount(text);
    final free = (amount == null || amount.$1 == 0) && _freeWords.hasMatch(text);

    if (!free) {
      // v1.4: only a real payment counts. Services keep sending course
      // updates, reminders and "your Coursera Plus" news after you stop
      // paying; without an amount AND payment wording they are not receipts,
      // so they no longer keep an ended subscription alive.
      if (amount == null || !hasPaymentEvidence(text)) return null;
      // Unknown senders also need subscription wording (else every shop receipt).
      if (known == null && !_subscriptionWords.hasMatch(text)) return null;
    }

    final name = known?.name ?? _nameFromSender(m);
    final cycle = _yearlyWords.hasMatch(text)
        ? BillingCycle.yearly
        : _weeklyWords.hasMatch(text)
        ? BillingCycle.weekly
        : BillingCycle.monthly;
    final plan = _findPlan(text);

    return SubscriptionCandidate(
      serviceKey: serviceKeyFor(name),
      name: name,
      plan: plan,
      price: free ? null : amount?.$1,
      currency: amount?.$2 ?? 'USD',
      cycle: cycle,
      categoryId: known?.categoryId ?? guessCategory('$name $text'),
      renewalDate: _findRenewalDate(text, m.date),
      senderEmail: m.fromEmail,
      accountUrl: known?.accountUrl,
      tmdbProviderId: known?.tmdbProviderId,
      messageId: m.id,
      emailDate: m.date,
      subject: subject,
      isFree: free,
    );
  }

  // ---------------------------------------------------------------- amount
  /// Returns (amount, ISO currency) of the most likely price in [text].
  static (double, String)? findAmount(String text) {
    final found = <({double value, String currency, int score, int pos})>[];
    for (final re in _amountPatterns) {
      for (final m in re.allMatches(text)) {
        final g1 = m.group(1)!, g2 = m.group(2)!;
        final isSymbolFirst = RegExp(r'[^\d]').hasMatch(g1.substring(0, 1));
        final rawNum = isSymbolFirst ? g2 : g1;
        final rawCur = isSymbolFirst ? g1 : g2;
        final value = parseNumber(rawNum);
        if (value == null || value > 100000) continue;
        var score = 0;
        final before = text.substring((m.start - 60).clamp(0, text.length), m.start);
        final around = text.substring((m.start - 80).clamp(0, text.length), (m.end + 40).clamp(0, text.length));
        if (_amountKeywords.hasMatch(before)) score += 3;
        if (_subscriptionWords.hasMatch(before)) score += 1;
        if (_membershipNearby.hasMatch(around)) score += 2;
        if (_productNearby.hasMatch(before)) score -= 4;
        found.add((value: value, currency: currencyCode(rawCur), score: score, pos: m.start));
      }
    }
    if (found.isEmpty) return null;
    found.sort((a, b) => b.score != a.score ? b.score.compareTo(a.score) : a.pos.compareTo(b.pos));
    return (found.first.value, found.first.currency);
  }

  static String currencyCode(String raw) {
    switch (raw.trim().toUpperCase()) {
      case r'$':
      case 'USD':
        return 'USD';
      case '€':
      case 'EUR':
        return 'EUR';
      case '£':
      case 'GBP':
        return 'GBP';
      case '₺':
      case 'TL':
      case 'TRY':
        return 'TRY';
      default:
        return 'USD';
    }
  }

  /// "1.234,56" -> 1234.56, "1,234.56" -> 1234.56, "149,99" -> 149.99, "59" -> 59
  static double? parseNumber(String raw) {
    var s = raw.replaceAll(' ', '');
    final lastComma = s.lastIndexOf(',');
    final lastDot = s.lastIndexOf('.');
    if (lastComma != -1 && lastDot != -1) {
      if (lastComma > lastDot) {
        s = s.replaceAll('.', '').replaceAll(',', '.');
      } else {
        s = s.replaceAll(',', '');
      }
    } else if (lastComma != -1) {
      final decimals = s.length - lastComma - 1;
      s = decimals <= 2 ? s.replaceAll(',', '.') : s.replaceAll(',', '');
    } else if (lastDot != -1) {
      final decimals = s.length - lastDot - 1;
      if (decimals == 3 && s.indexOf('.') == lastDot && s.length > 4) s = s.replaceAll('.', '');
      if (decimals == 3 && s.indexOf('.') != lastDot) s = s.replaceAll('.', '');
    }
    return double.tryParse(s);
  }

  // ---------------------------------------------------------------- dates
  static const _months = {
    'jan': 1,
    'feb': 2,
    'mar': 3,
    'apr': 4,
    'may': 5,
    'jun': 6,
    'jul': 7,
    'aug': 8,
    'sep': 9,
    'oct': 10,
    'nov': 11,
    'dec': 12,
    'oca': 1,
    'şub': 2,
    'sub': 2,
    'nis': 4,
    'haz': 6,
    'tem': 7,
    'ağu': 8,
    'agu': 8,
    'eyl': 9,
    'eki': 10,
    'kas': 11,
    'ara': 12,
  };
  static const _mar = 'mart';
  static const _may = 'mayıs';

  static int? _month(String word) {
    final w = word.toLowerCase();
    if (w.startsWith(_mar)) return 3;
    if (w.startsWith(_may) || w.startsWith('mayis')) return 5;
    if (w.length < 3) return null;
    return _months[w.substring(0, 3)];
  }

  static final _dateMonthName1 = RegExp(r'\b([A-Za-zÇçĞğİıÖöŞşÜü]{3,9})\.?\s+(\d{1,2})(?:st|nd|rd|th)?,?\s+(\d{4})');
  static final _dateMonthName2 = RegExp(r'\b(\d{1,2})(?:st|nd|rd|th)?\.?\s+([A-Za-zÇçĞğİıÖöŞşÜü]{3,9})\.?,?\s+(\d{4})');
  static final _dateIso = RegExp(r'\b(\d{4})-(\d{2})-(\d{2})\b');
  static final _dateNumeric = RegExp(r'\b(\d{1,2})[./](\d{1,2})[./](\d{4})\b');

  DateTime? _findRenewalDate(String text, DateTime emailDate) {
    for (final kw in _renewKeywords.allMatches(text)) {
      final end = (kw.end + 90).clamp(0, text.length);
      final start = (kw.start - 40).clamp(0, text.length);
      final window = text.substring(start, end);
      final d = parseDate(window);
      if (d != null && d.isAfter(emailDate.subtract(const Duration(days: 1)))) return d;
    }
    return null;
  }

  static DateTime? parseDate(String s) {
    DateTime? valid(int y, int m, int d) {
      if (m < 1 || m > 12 || d < 1 || d > 31 || y < 2000 || y > 2100) return null;
      final dt = DateTime(y, m, d);
      return dt.month == m ? dt : null;
    }

    var m = _dateIso.firstMatch(s);
    if (m != null) {
      final r = valid(int.parse(m[1]!), int.parse(m[2]!), int.parse(m[3]!));
      if (r != null) return r;
    }
    m = _dateMonthName1.firstMatch(s);
    if (m != null) {
      final mon = _month(m[1]!);
      if (mon != null) {
        final r = valid(int.parse(m[3]!), mon, int.parse(m[2]!));
        if (r != null) return r;
      }
    }
    m = _dateMonthName2.firstMatch(s);
    if (m != null) {
      final mon = _month(m[2]!);
      if (mon != null) {
        final r = valid(int.parse(m[3]!), mon, int.parse(m[1]!));
        if (r != null) return r;
      }
    }
    m = _dateNumeric.firstMatch(s);
    if (m != null) {
      final a = int.parse(m[1]!), b = int.parse(m[2]!), y = int.parse(m[3]!);
      // Day-first (most of the world) unless that is impossible.
      return valid(y, b, a) ?? valid(y, a, b);
    }
    return null;
  }

  // ---------------------------------------------------------------- misc
  String? _findPlan(String text) {
    final m = _planRegex.firstMatch(text);
    if (m == null) return null;
    final word = m[1]!;
    final pretty = word[0].toUpperCase() + word.substring(1).toLowerCase();
    return '$pretty plan';
  }

  String _nameFromSender(EmailMessage m) {
    var name = m.fromName
        .replaceAll(
          RegExp(r'\b(team|billing|support|no-?reply|noreply|payments?|receipts?|accounts?|info|ekibi)\b', caseSensitive: false),
          '',
        )
        .replaceAll(RegExp(r'[^\w\s+&.-]'), '')
        .trim();
    if (name.length < 2) {
      final parts = m.fromDomain.split('.');
      final base = parts.length >= 2 ? parts[parts.length - 2] : m.fromDomain;
      name = base.isEmpty ? 'Unknown service' : base[0].toUpperCase() + base.substring(1);
    }
    return name;
  }

  /// Best-effort category from words in the name and email.
  static String guessCategory(String text) {
    final t = text.toLowerCase();
    bool has(String pattern) => RegExp(pattern).hasMatch(t);
    if (has(r'course|learn|class|lesson|academy|university|language|kurs|eğitim|egitim|ders')) return Category.education;
    if (has(r'movie|film|series|tv\b|stream|episode|dizi|sinema')) return Category.films;
    if (has(r'music|song|playlist|podcast|audio|müzik|muzik')) return Category.music;
    if (has(r'game|gaming|xbox|playstation|steam|nintendo|oyun')) return Category.gaming;
    if (has(r'gym|fitness|workout|running|sport|training|yoga|spor')) return Category.sports;
    if (has(r'cloud|storage|software|app|pro plan|workspace|vpn|password|ai\b')) return Category.productivity;
    return Category.other;
  }
}

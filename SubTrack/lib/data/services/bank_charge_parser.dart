import '../../models/email_models.dart';
import 'receipt_parser.dart';

/// Approach C: reads card-spending alerts from banks ("1234 ile biten
/// kartınızla AMAZON PRIME işyerinden 79,00 TL harcama yapılmıştır") and turns
/// them into [ChargeEvent]s. It also turns plain receipts from unknown senders
/// into charges, so the recurring detector (approach B) can look at them.
class BankChargeParser {
  const BankChargeParser();

  /// Email domains of banks and e-money apps (Türkiye first, then global).
  static const bankDomains = [
    'garantibbva.com.tr',
    'garanti.com.tr',
    'bonus.com.tr',
    'isbank.com.tr',
    'iscep.com.tr',
    'maximum.com.tr',
    'akbank.com',
    'axess.com.tr',
    'yapikredi.com.tr',
    'worldcard.com.tr',
    'ziraatbank.com.tr',
    'ziraat.com.tr',
    'bankkart.com.tr',
    'halkbank.com.tr',
    'paraf.com.tr',
    'vakifbank.com.tr',
    'qnb.com.tr',
    'qnbfinansbank.com',
    'cardfinans.com.tr',
    'enpara.com',
    'denizbank.com',
    'teb.com.tr',
    'ing.com.tr',
    'ingbank.com.tr',
    'kuveytturk.com.tr',
    'albaraka.com.tr',
    'sekerbank.com.tr',
    'fibabanka.com.tr',
    'odeabank.com.tr',
    'hsbc.com.tr',
    'burgan.com.tr',
    'anadolubank.com.tr',
    'papara.com',
    'ininal.com',
    'param.com.tr',
    'tosla.com',
    'colendi.com',
    'midas.app',
    'revolut.com',
    'wise.com',
    'chase.com',
    'capitalone.com',
    'americanexpress.com',
    'citi.com',
    'n26.com',
    'monzo.com',
  ];

  /// Words that mean "your card was charged".
  static final _chargeWords = RegExp(
    r'harcama|alışveriş|alisveris|ödeme yapıl|tahsil edil|çekildi|kartınızdan|kartınızla|kartınız ile|ile biten|'
    r'card ending|was charged|purchase|transaction|you spent|payment of',
    caseSensitive: false,
  );
  static final _refundWords = RegExp(r'iade|refund|geri ödeme|reversal|iptal edildi|cancelled transaction', caseSensitive: false);

  /// Merchant patterns, most specific first. Group 1 is the merchant.
  static final _merchantPatterns = <RegExp>[
    RegExp(r'(?:üye\s+)?(?:işyeri|isyeri|merchant|i̇şyeri)\s*(?:adı)?\s*[:：]\s*([^\n,;]{2,40})', caseSensitive: false),
    RegExp(
      r"([A-Z0-9][A-Z0-9*.&/'\- ]{1,40}?)\s*(?:üye\s+)?(?:işyerinde|işyerinden|isyerinde|isyerinden|i̇şyerinde|firmasında|firmasından|mağazasında)",
    ),
    RegExp(r"([A-Z0-9][A-Z0-9*.&/\- ]{1,40}?)['’]?\s?(?:d[ae]n|t[ae]n)\s+[\d.,]+\s*(?:TL|₺|TRY)"),
    RegExp(r'\bat\s+([A-Z0-9][A-Z0-9*.&/\- ]{1,40}?)(?:\s+(?:on|with|using|for)\b|[.,\n])'),
    RegExp(r'(?:açıklama|aciklama|description)\s*[:：]\s*([^\n,;]{2,40})', caseSensitive: false),
  ];

  /// Merchant text on statements → the known service it belongs to.
  static final _aliases = <(RegExp, String)>[
    (RegExp(r'AMAZON\s*PRIME|AMZN\s*PRIME|PRIME\s*VIDEO|PRIMEVIDEO|AMAZON\s*DIGITAL', caseSensitive: false), 'Amazon Prime'),
    (RegExp(r'TRENDYOL\s*\*?\s*PLUS|TY\s*PLUS', caseSensitive: false), 'Trendyol Plus'),
    (RegExp(r'HEPSIBURADA\s*\*?\s*PREMIUM|HEPSI\s*PREMIUM|HB\s*PREMIUM', caseSensitive: false), 'Hepsiburada Premium'),
    (RegExp(r'NETFLIX', caseSensitive: false), 'Netflix'),
    (RegExp(r'SPOTIFY', caseSensitive: false), 'Spotify Premium'),
    (RegExp(r'DISNEY', caseSensitive: false), 'Disney+'),
    (RegExp(r'YOUTUBE', caseSensitive: false), 'YouTube Premium'),
    (RegExp(r'EXXEN', caseSensitive: false), 'Exxen'),
    (RegExp(r'BLU\s*TV|HBO\s*MAX|MAX\.COM', caseSensitive: false), 'HBO Max'),
    (RegExp(r'\bGAIN\b', caseSensitive: false), 'Gain'),
    (RegExp(r'\bTOD\b|BEIN\s*CONNECT', caseSensitive: false), 'TOD'),
    (RegExp(r'TABII', caseSensitive: false), 'Tabii'),
    (RegExp(r'\bMUBI\b', caseSensitive: false), 'MUBI'),
    (RegExp(r'APPLE\.COM/BILL|APPLE\s*SERVICES|ITUNES', caseSensitive: false), 'Apple Services'),
    (RegExp(r'GOOGLE\s*\*?\s*(GOOGLE\s*)?ONE|GOOGLE\s*STORAGE', caseSensitive: false), 'Google One'),
    (RegExp(r'OPENAI|CHATGPT', caseSensitive: false), 'ChatGPT Plus'),
    (RegExp(r'ANTHROPIC|CLAUDE\.AI', caseSensitive: false), 'Claude Pro'),
    (RegExp(r'XBOX|GAME\s*PASS', caseSensitive: false), 'Xbox Game Pass'),
    (RegExp(r'MICROSOFT\s*\*?\s*365|OFFICE\s*365', caseSensitive: false), 'Microsoft 365'),
    (RegExp(r'PLAYSTATION|PSN|SONY\s*INTERACTIVE', caseSensitive: false), 'PlayStation Plus'),
    (RegExp(r'DUOLINGO', caseSensitive: false), 'Duolingo'),
    (RegExp(r'STORYTEL', caseSensitive: false), 'Storytel'),
    (RegExp(r'UDEMY', caseSensitive: false), 'Udemy'),
    (RegExp(r'COURSERA', caseSensitive: false), 'Coursera Plus'),
    (RegExp(r'CANVA', caseSensitive: false), 'Canva Pro'),
    (RegExp(r'NOTION', caseSensitive: false), 'Notion'),
    (RegExp(r'ADOBE', caseSensitive: false), 'Adobe Creative Cloud'),
    (RegExp(r'DROPBOX', caseSensitive: false), 'Dropbox'),
    (RegExp(r'UBER\s*\*?\s*ONE', caseSensitive: false), 'Uber One'),
    (RegExp(r'DISCORD', caseSensitive: false), 'Discord Nitro'),
    (RegExp(r'STRAVA', caseSensitive: false), 'Strava'),
    (RegExp(r'LINKEDIN', caseSensitive: false), 'LinkedIn Learning'),
    (RegExp(r'DEEZER', caseSensitive: false), 'Deezer'),
    (RegExp(r'AUDIBLE', caseSensitive: false), 'Audible'),
  ];

  /// Payment processors that prefix the real merchant ("IYZICO*SPORSALONU").
  static final _processorPrefix = RegExp(
    r'^(IYZICO|IYZ|PAYTR|PAYU|PAYPAL|PP|SQ|SP|PADDLE|STRIPE|GOOGLE|APPLE\.COM)\s*\*\s*',
    caseSensitive: false,
  );
  static final _trailingNoise = RegExp(
    r'\s+(ISTANBUL|İSTANBUL|ANKARA|IZMIR|İZMİR|TR|TUR|TURKEY|TÜRKİYE|LUXEMBOURG|LUX|IE|IRL|DUBLIN|NL|US|USA|GB|UK|CA|SAN FRANCISCO|AMSTERDAM)\b.*$',
    caseSensitive: false,
  );

  static bool isBankSender(EmailMessage m) {
    final d = m.fromDomain;
    return bankDomains.any((b) => d == b || d.endsWith('.$b'));
  }

  static bool isNotification(EmailMessage m) => m.fromEmail.startsWith('notification@');

  /// Which known service a merchant string belongs to, if any.
  static String? aliasFor(String merchantOrText) {
    for (final (re, name) in _aliases) {
      if (re.hasMatch(merchantOrText)) return name;
    }
    return null;
  }

  /// Bank email or notification → charge. Null if it is not a card charge.
  ChargeEvent? parseBankCharge(EmailMessage m) {
    final text = '${m.subject}\n${m.body}';
    if (!_chargeWords.hasMatch(text) || _refundWords.hasMatch(text)) return null;
    final amount = RuleBasedReceiptParser.findAmount(text);
    if (amount == null || amount.$1 <= 0) return null;

    String? merchant;
    for (final re in _merchantPatterns) {
      final match = re.firstMatch(text);
      if (match != null) {
        final cleaned = cleanMerchant(match.group(1)!);
        if (cleaned.length >= 2) {
          merchant = cleaned;
          break;
        }
      }
    }
    final known = aliasFor(merchant ?? '') ?? aliasFor(text);
    merchant ??= known?.toUpperCase();
    if (merchant == null) return null;
    return ChargeEvent(
      merchant: merchant,
      amount: amount.$1,
      currency: amount.$2,
      date: m.date,
      messageId: m.id,
      subject: m.subject,
      knownName: known,
      source: isNotification(m) ? 'notification' : 'bank',
    );
  }

  /// A plain receipt from an unknown sender ("Ödemeniz alındı · 750,00 TL")
  /// without subscription wording. On its own it is not a subscription, but
  /// several of them a month apart are (approach B).
  ChargeEvent? parseReceiptCharge(EmailMessage m) {
    final text = '${m.subject}\n${m.body}';
    if (RuleBasedReceiptParser.isOrderSubject(m.subject)) return null;
    if (!RegExp(r'receipt|invoice|payment|paid|makbuz|fatura|ödeme|odeme|tahsil', caseSensitive: false).hasMatch(text)) return null;
    final amount = RuleBasedReceiptParser.findAmount(text);
    if (amount == null || amount.$1 <= 0) return null;
    final name = m.fromName.trim().isNotEmpty ? m.fromName.trim() : m.fromDomain;
    if (name.isEmpty) return null;
    return ChargeEvent(
      merchant: cleanMerchant(name),
      amount: amount.$1,
      currency: amount.$2,
      date: m.date,
      messageId: m.id,
      subject: m.subject,
      knownName: aliasFor(name),
      source: 'receipt',
    );
  }

  /// "IYZICO*SPORSALONU ISTANBUL TR" → "SPORSALONU"
  static String cleanMerchant(String raw) {
    var s = raw.trim().replaceAll(RegExp(r'\s+'), ' ');
    s = s.replaceFirst(_processorPrefix, '');
    s = s.replaceFirst(_trailingNoise, '');
    s = s.replaceAll(RegExp(r'''^[\s"'“”‘’*.:-]+|[\s"'“”‘’*.:-]+$'''), '');
    return s.toUpperCase();
  }
}

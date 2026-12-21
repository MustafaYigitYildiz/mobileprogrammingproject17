import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';

import '../../models/email_models.dart';
import 'bank_charge_parser.dart';
import 'google_auth_service.dart';
import 'known_services.dart';

/// Where billing emails come from: the real Gmail API or the demo inbox.
abstract class EmailSource {
  /// Ids of emails that look like receipts, newest first.
  /// [onProgress] reports (searches done, searches total) while searching.
  Future<List<String>> findBillingMessageIds({DateTime? since, void Function(int done, int total)? onProgress});
  Future<EmailMessage> getMessage(String id);

  /// False if a search failed, so the inbox was not fully read. A cleanup
  /// that hides "no longer found" subscriptions only runs on complete scans.
  bool get complete => true;
}

class GmailApiException implements Exception {
  final int status;
  final String message;
  const GmailApiException(this.status, this.message);
  @override
  String toString() => 'Gmail API error $status: $message';
}

/// Talks to the Gmail REST API (v1) over HTTPS with the user's OAuth token.
class GmailService implements EmailSource {
  /// [allowPrompt]: may open Google's permission screen when the token can't
  /// be refreshed silently. False for the background weekly auto-scan, so the
  /// app never shows a Google screen on its own at launch.
  GmailService(this._auth, {http.Client? client, this.allowPrompt = true}) : _http = client ?? http.Client();

  final AuthService _auth;
  final http.Client _http;
  final bool allowPrompt;
  String? _token;

  /// Set once access could not be obtained, so the other searches stop at
  /// once instead of each asking Google again.
  bool _noAccess = false;

  bool _searchFailed = false;

  @override
  bool get complete => !_searchFailed;

  static const _base = 'https://gmail.googleapis.com/gmail/v1/users/me';
  static const maxMessages = 400;

  /// Gmail search used to find billing emails from the last year.
  static const query =
      '(category:purchases OR subject:(receipt OR invoice OR subscription OR renewal OR '
      '"payment confirmation" OR "free trial" OR membership OR "your plan" OR fatura OR makbuz OR abonelik OR '
      'üyelik OR üyeliğiniz OR aboneliğiniz OR yenileme OR yenilendi OR ödeme OR prime)) -in:chats';

  Future<Map<String, dynamic>> _get(String path, {Map<String, String>? params}) async {
    final uri = Uri.parse('$_base$path').replace(queryParameters: params);
    for (var attempt = 0; attempt < 3; attempt++) {
      if (_noAccess) throw const GmailApiException(401, 'Gmail access was not granted.');
      _token ??= await _freshToken();
      if (_token == null) {
        _noAccess = true;
        throw const GmailApiException(401, 'Gmail access was not granted.');
      }
      final http.Response res;
      try {
        res = await _http.get(uri, headers: {'Authorization': 'Bearer $_token', 'Accept': 'application/json'}).timeout(requestTimeout);
      } on TimeoutException {
        if (attempt == 2) throw const GmailApiException(504, 'Gmail is not responding. Check your connection and try again.');
        continue;
      }
      if (res.statusCode == 200) return jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
      if (res.statusCode == 401 && attempt == 0) {
        _token = null; // expired: fetch a fresh token once
        continue;
      }
      if (res.statusCode == 429 || res.statusCode >= 500) {
        await Future<void>.delayed(Duration(milliseconds: 600 * (attempt + 1)));
        continue;
      }
      throw GmailApiException(res.statusCode, res.reasonPhrase ?? 'request failed');
    }
    throw const GmailApiException(503, 'Gmail is not responding. Try again later.');
  }

  /// Advertising never lives in these tabs' receipts (Tanıtımlar, Sosyal, Forumlar).
  static const skipTabs = '-category:promotions -category:social -category:forums';

  /// A single Gmail request never waits longer than this.
  static const requestTimeout = Duration(seconds: 25);

  /// Silent token first; if Google needs the user again, show its dialog
  /// instead of failing forever.
  Future<String?> _freshToken() async {
    try {
      final silent = await _auth.getAccessToken().timeout(const Duration(seconds: 20));
      if (silent != null) return silent;
    } catch (_) {}
    if (!allowPrompt) return null;
    try {
      return await _auth.getAccessToken(interactive: true).timeout(const Duration(minutes: 2));
    } catch (_) {
      return null;
    }
  }

  /// Messages read per known service (approach A).
  static const perServiceLimit = 25;

  /// Bank card-spending alerts (approach C).
  static const bankLimit = 300;
  static String get bankQuery =>
      '(from:(${BankChargeParser.bankDomains.join(' OR ')}) OR "harcama bildirimi" OR kartınızdan OR kartınızla OR '
      '"ile biten kartınız" OR "card ending") -in:chats';

  /// Runs up to [limit] results of one Gmail search.
  Future<List<String>> _search(String q, int limit) async {
    final ids = <String>[];
    String? pageToken;
    do {
      final json = await _get('/messages', params: {'q': q, 'maxResults': '${limit.clamp(1, 100)}', 'pageToken': ?pageToken});
      for (final m in (json['messages'] as List? ?? const [])) {
        ids.add((m as Map)['id'] as String);
      }
      pageToken = json['nextPageToken'] as String?;
    } while (pageToken != null && ids.length < limit);
    return ids.take(limit).toList();
  }

  /// Three searches, so order emails can never crowd out the rest:
  /// A) a small search per known service (e.g. `from:amazon.com.tr prime`),
  /// C) bank card-spending alerts, and the general receipt search.
  @override
  Future<List<String>> findBillingMessageIds({DateTime? since, void Function(int done, int total)? onProgress}) async {
    final window = since == null ? 'newer_than:2y' : 'after:${since.millisecondsSinceEpoch ~/ 1000}';
    final ids = <String>{};

    // A: one query per known service, eight at a time. A quick refresh only
    // re-checks the marketplaces; the general search below covers the rest.
    final services = since == null ? knownServices.toList() : knownServices.where((s) => s.gmailHint != null).toList();
    final total = services.length + 2;
    var done = 0;
    onProgress?.call(done, total);
    for (var i = 0; i < services.length; i += 8) {
      final chunk = services.sublist(i, (i + 8).clamp(0, services.length));
      final results = await Future.wait(
        chunk.map(
          (s) => _search('${s.gmailQuery} $window $skipTabs', perServiceLimit).catchError((_) {
            _searchFailed = true;
            return <String>[];
          }),
        ),
      );
      for (final r in results) {
        ids.addAll(r);
      }
      done += chunk.length;
      onProgress?.call(done, total);
    }
    // C: bank alerts.
    ids.addAll(await _search('$bankQuery ${since == null ? 'newer_than:1y' : window} $skipTabs', bankLimit));
    onProgress?.call(++done, total);
    // General receipts from services we don't know yet.
    ids.addAll(await _search('$query ${since == null ? 'newer_than:1y' : window} $skipTabs', maxMessages));
    onProgress?.call(++done, total);
    return ids.toList();
  }

  @override
  Future<EmailMessage> getMessage(String id) async {
    final json = await _get('/messages/$id', params: {'format': 'full'});
    final payload = json['payload'] as Map<String, dynamic>? ?? const {};
    final headers = <String, String>{};
    for (final h in (payload['headers'] as List? ?? const [])) {
      final m = h as Map;
      headers[(m['name'] as String).toLowerCase()] = m['value'] as String;
    }
    final from = parseFrom(headers['from'] ?? '');
    final ms = int.tryParse(json['internalDate']?.toString() ?? '');
    return EmailMessage(
      id: id,
      fromName: from.$1,
      fromEmail: from.$2,
      subject: headers['subject'] ?? '',
      date: ms == null ? DateTime.now() : DateTime.fromMillisecondsSinceEpoch(ms),
      body: extractBody(payload),
    );
  }

  /// `Netflix <info@account.netflix.com>` -> ('Netflix', 'info@account.netflix.com')
  static (String, String) parseFrom(String raw) {
    final m = RegExp(r'^\s*"?([^"<]*?)"?\s*<([^>]+)>').firstMatch(raw);
    if (m != null) return (m[1]!.trim(), m[2]!.trim().toLowerCase());
    return ('', raw.trim().toLowerCase());
  }

  /// Prefers the text/plain part; otherwise strips the HTML part.
  static String extractBody(Map<String, dynamic> payload) {
    String? plain;
    String? html;
    void walk(Map<String, dynamic> part) {
      final mime = (part['mimeType'] as String? ?? '').toLowerCase();
      final data = (part['body'] as Map?)?['data'] as String?;
      if (data != null && data.isNotEmpty) {
        final text = _decode(data);
        if (mime == 'text/plain' && plain == null) plain = text;
        if (mime == 'text/html' && html == null) html = text;
      }
      for (final p in (part['parts'] as List? ?? const [])) {
        walk(p as Map<String, dynamic>);
      }
    }

    walk(payload);
    if (plain != null && plain!.trim().length > 40) return plain!;
    if (html != null) return stripHtml(html!);
    return plain ?? '';
  }

  static String _decode(String data) {
    var s = data.replaceAll('-', '+').replaceAll('_', '/');
    while (s.length % 4 != 0) {
      s += '=';
    }
    try {
      return utf8.decode(base64.decode(s), allowMalformed: true);
    } catch (_) {
      return '';
    }
  }

  static String stripHtml(String html) {
    var s = html
        .replaceAll(RegExp(r'<(style|script|head)[^>]*>[\s\S]*?</\1>', caseSensitive: false), ' ')
        .replaceAll(RegExp(r'<br\s*/?>|</p>|</div>|</tr>|</td>|</li>', caseSensitive: false), '\n')
        .replaceAll(RegExp(r'<[^>]+>'), ' ');
    const entities = {
      '&nbsp;': ' ',
      '&amp;': '&',
      '&lt;': '<',
      '&gt;': '>',
      '&quot;': '"',
      '&#39;': "'",
      '&#36;': r'$',
      '&euro;': '€',
      '&pound;': '£',
      '&#8378;': '₺',
      '&#x20BA;': '₺',
    };
    entities.forEach((k, v) => s = s.replaceAll(k, v));
    s = s.replaceAllMapped(RegExp(r'&#(\d+);'), (m) => String.fromCharCode(int.parse(m[1]!)));
    return s.replaceAll(RegExp(r'[ \t]+'), ' ').replaceAll(RegExp(r'\n\s*\n+'), '\n').trim();
  }
}

/// A realistic sample inbox, used when Google Sign-In is not configured yet
/// (or for presentations). Dates are relative to today so renewals are
/// always upcoming, and Netflix renews tomorrow to show the reminder.
class DemoEmailSource implements EmailSource {
  @override
  bool get complete => true;

  DemoEmailSource({DateTime? now}) : _now = now ?? DateTime.now() {
    _build();
  }

  final DateTime _now;
  final Map<String, EmailMessage> _messages = {};
  static final _fmt = DateFormat('MMMM d, y', 'en_US');

  DateTime _day(int offset) => DateTime(_now.year, _now.month, _now.day + offset, 9, 30);

  void _add(String id, String fromName, String fromEmail, String subject, DateTime date, String body) {
    _messages[id] = EmailMessage(id: id, fromName: fromName, fromEmail: fromEmail, subject: subject, date: date, body: body);
  }

  /// One receipt per past billing period, newest renewal = [renewIn] days.
  void _monthly(String key, String name, String email, String price, String plan, int renewIn, {int history = 3, bool yearly = false}) {
    for (var k = 1; k <= history; k++) {
      final next = DateTime(_now.year, _now.month - (yearly ? 12 * (k - 1) : k - 1), _now.day + renewIn);
      final paid = yearly ? DateTime(next.year - 1, next.month, next.day, 8) : DateTime(next.year, next.month - 1, next.day, 8);
      if (paid.isAfter(_now)) continue;
      _add(
        '$key-$k',
        name,
        email,
        'Your $name receipt',
        paid,
        'Thanks for your payment.\n$plan · ${yearly ? 'Annual' : 'Monthly'} subscription\nTotal charged: $price\n'
            'Your subscription renews on ${_fmt.format(next)}.\nManage your membership in your account settings.',
      );
    }
  }

  void _build() {
    _monthly('nf', 'Netflix', 'info@account.netflix.com', r'$15.49', 'Standard plan', 1, history: 8);
    _monthly('dp', 'Disney+', 'disneyplus@mail.disneyplus.com', r'$13.99', 'Standard plan', 23, history: 5);
    _monthly('mb', 'MUBI', 'hello@mubi.com', r'$8.99', 'Standard plan', 11, history: 4);
    _monthly('sp', 'Spotify', 'no-reply@spotify.com', r'$10.99', 'Premium Individual plan', 14, history: 6);
    _monthly('xb', 'Xbox', 'microsoft-noreply@xbox.com', r'$16.99', 'Ultimate membership', 21, history: 3);
    _monthly('co', 'Coursera', 'no-reply@coursera.org', r'$59.00', 'Coursera Plus', 24, history: 2);
    _monthly('nt', 'Notion', 'team@makenotion.com', r'$10.00', 'Plus plan', 9, history: 3);
    _monthly('gp', 'OpenAI', 'noreply@tm.openai.com', r'$20.00', 'ChatGPT Plus', 5, history: 4);
    _monthly('st', 'Strava', 'no-reply@strava.com', r'$79.99', 'Premium membership', 68, history: 1, yearly: true);
    // Turkish receipt in lira
    _add(
      'ex-1',
      'Exxen',
      'bilgi@exxen.com',
      'Exxen üyelik ödemeniz alındı',
      _day(-17),
      'Merhaba,\nExxen aylık üyelik ödemeniz başarıyla alındı.\nToplam tutar: ₺199,90\n'
          'Üyeliğiniz ${DateFormat('d.MM.y').format(_day(13))} tarihinde yenilenecektir.',
    );
    // free plans
    _add(
      'du-1',
      'Duolingo',
      'hello@duolingo.com',
      'Welcome to your free plan',
      _day(-40),
      "You're on the Duolingo free plan. Upgrade to Super anytime – your free plan never expires.",
    );
    _add(
      'yt-1',
      'YouTube',
      'noreply-purchases@youtube.com',
      'Your YouTube Premium free trial has started',
      _day(-6),
      'Your free trial of YouTube Premium Individual has started. Your trial ends in 1 month.',
    );
    _add(
      'li-1',
      'LinkedIn',
      'billing@linkedin.com',
      'Your LinkedIn Learning free trial',
      _day(-3),
      'Your 1-month free trial of LinkedIn Learning has started. Membership is free during the trial.',
    );
    // noise the parser must ignore
    _add(
      'nf-news',
      'Netflix',
      'info@mailer.netflix.com',
      'New on Netflix this week',
      _day(-2),
      "Top picks for you: three new series and a documentary you'll love.",
    );
    _add(
      'amz-1',
      'Amazon.com',
      'auto-confirm@amazon.com',
      'Your Amazon.com order of USB-C cable',
      _day(-12),
      'Order total: \$12.99. Arriving Thursday.',
    );
    _add('bank-1', 'My Bank', 'alerts@mybank.com', 'Security alert', _day(-4), 'A new device signed in to your account.');

    // ---- approach C + B: bank card alerts (no email from the merchant) ----
    void card(String id, String bank, String domain, int dayOffset, String merchant, String amount) => _add(
      id,
      bank,
      'bilgilendirme@$domain',
      'Kredi kartı harcama bildirimi',
      _day(dayOffset),
      'Sayın müşterimiz, 4821 ile biten kartınızla ${DateFormat('dd.MM.y').format(_day(dayOffset))} tarihinde '
          '$merchant işyerinden $amount tutarında harcama yapılmıştır.',
    );
    for (var k = 0; k < 3; k++) {
      card('gb-prime-$k', 'Garanti BBVA', 'garantibbva.com.tr', -4 - 30 * k, 'AMAZON PRIME TR', '79,00 TL');
      card('ak-apple-$k', 'Akbank', 'akbank.com', -9 - 30 * k, 'APPLE.COM/BILL ITUNES.COM', '39,99 TL');
      card('ak-gym-$k', 'Akbank', 'akbank.com', -2 - 30 * k, 'IYZICO*FITLIFE SPOR SALONU ISTANBUL', '750,00 TL');
    }
    card('ib-typlus-0', 'İş Bankası', 'isbank.com.tr', -12, 'TRENDYOL*PLUS', '59,99 TL');
    card('ib-typlus-1', 'İş Bankası', 'isbank.com.tr', -42, 'TRENDYOL*PLUS', '59,99 TL');
    // one-off shopping on the same card: must NOT become a subscription
    card('gb-shop-1', 'Garanti BBVA', 'garantibbva.com.tr', -6, 'TRENDYOL', '849,90 TL');
    card('gb-shop-2', 'Garanti BBVA', 'garantibbva.com.tr', -21, 'MIGROS', '412,35 TL');
    // ---- v1.3: advertising must be ignored, cancellations remove a subscription ----
    _add(
      'go-promo',
      'Google One',
      'googleone-noreply@google.com',
      'Google One ile depolama alanını genişlet: aylık 37,99 TL',
      _day(-5),
      "2 TB'a kadar depolama alanı, aylık 37,99 TL'den başlayan fiyatlarla. Abonelikten çıkmak için tıklayın.",
    );
    _add(
      'xb-cancel',
      'Xbox',
      'microsoft-noreply@xbox.com',
      'Your Xbox Game Pass membership has been cancelled',
      _day(-1),
      "We're sorry to see you go. Your Game Pass Ultimate membership won't renew.",
    );
    // ---- approach A: membership email from a marketplace ----
    _add(
      'hb-prem',
      'Hepsiburada',
      'bilgi@hepsiburada.com',
      'Premium üyeliğin yenilendi',
      _day(-15),
      'Hepsiburada Premium üyelik ücretin 39,99 TL kartından tahsil edildi. Aylık üyeliğin '
          '${DateFormat('dd.MM.y').format(_day(15))} tarihinde yenilenecek.',
    );
  }

  @override
  Future<List<String>> findBillingMessageIds({DateTime? since, void Function(int done, int total)? onProgress}) async {
    onProgress?.call(0, 1);
    await Future<void>.delayed(const Duration(milliseconds: 500));
    final list = _messages.values.where((m) => since == null || m.date.isAfter(since)).toList()..sort((a, b) => b.date.compareTo(a.date));
    return list.map((m) => m.id).toList();
  }

  @override
  Future<EmailMessage> getMessage(String id) async {
    await Future<void>.delayed(const Duration(milliseconds: 90));
    return _messages[id]!;
  }
}

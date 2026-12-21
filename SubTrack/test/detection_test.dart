import 'package:flutter_test/flutter_test.dart';
import 'package:subtrack/data/services/bank_charge_parser.dart';
import 'package:subtrack/data/services/gmail_service.dart';
import 'package:subtrack/data/services/known_services.dart';
import 'package:subtrack/data/services/receipt_parser.dart';
import 'package:subtrack/data/services/recurring_detector.dart';
import 'package:subtrack/models/billing_cycle.dart';
import 'package:subtrack/models/email_models.dart';

EmailMessage msg(String from, String subject, String body, DateTime date, {String name = 'Bank'}) =>
    EmailMessage(id: '$subject$date', fromName: name, fromEmail: from, subject: subject, date: date, body: body);

void main() {
  const bank = BankChargeParser();
  const detector = RecurringDetector();
  final now = DateTime(2026, 11, 7);

  group('A · per-service Gmail queries', () {
    test('marketplace memberships search only membership emails', () {
      final prime = knownServices.firstWhere((s) => s.name == 'Amazon Prime');
      expect(prime.gmailQuery, contains('from:(amazon.com OR amazon.com.tr'));
      expect(prime.gmailQuery, contains('prime'));
      final netflix = knownServices.firstWhere((s) => s.name == 'Netflix');
      expect(netflix.gmailQuery, 'from:(netflix.com)');
    });
  });

  group('C · bank card alerts', () {
    test('Garanti style: "... işyerinden 79,00 TL"', () {
      final c = bank.parseBankCharge(
        msg(
          'bilgilendirme@garantibbva.com.tr',
          'Harcama bildirimi',
          '4821 ile biten kartınızla 07.11.2026 tarihinde AMAZON PRIME TR işyerinden 79,00 TL tutarında harcama yapılmıştır.',
          now,
        ),
      )!;
      expect(c.merchant, 'AMAZON PRIME');
      expect(c.knownName, 'Amazon Prime');
      expect(c.amount, 79.0);
      expect(c.currency, 'TRY');
    });

    test('İş Bankası style: "üye işyerinde"', () {
      final c = bank.parseBankCharge(
        msg(
          'bilgi@isbank.com.tr',
          'Kartınızdan alışveriş yapıldı',
          'Kartınızdan HEPSIBURADA PREMIUM üye işyerinde 39,99 TL tutarında alışveriş yapılmıştır.',
          now,
        ),
      )!;
      expect(c.knownName, 'Hepsiburada Premium');
      expect(c.amount, 39.99);
    });

    test('English style: "at NETFLIX.COM"', () {
      final c = bank.parseBankCharge(
        msg('alerts@chase.com', 'Your card was charged', r'A charge of $15.49 at NETFLIX.COM was made with your card ending 1234.', now),
      )!;
      expect(c.knownName, 'Netflix');
      expect(c.currency, 'USD');
    });

    test('payment processor prefix and city are removed', () {
      expect(BankChargeParser.cleanMerchant('IYZICO*FITLIFE SPOR SALONU ISTANBUL TR'), 'FITLIFE SPOR SALONU');
      expect(BankChargeParser.cleanMerchant('PAYPAL *SPOTIFY'), 'SPOTIFY');
    });

    test('refunds and security mails are ignored', () {
      expect(bank.parseBankCharge(msg('x@akbank.com', 'İade', 'NETFLIX işyerinden 149,99 TL iade edilmiştir.', now)), isNull);
      expect(bank.parseBankCharge(msg('x@akbank.com', 'Güvenlik', 'Yeni bir cihazdan giriş yapıldı.', now)), isNull);
    });
  });

  group('B · recurring charges', () {
    ChargeEvent ch(String merchant, double amount, int daysAgo, {String? known}) => ChargeEvent(
      merchant: merchant,
      amount: amount,
      currency: 'TRY',
      date: now.subtract(Duration(days: daysAgo)),
      messageId: '$merchant$daysAgo',
      subject: 's',
      knownName: known,
      source: 'bank',
    );

    test('a monthly gym charge becomes a subscription', () {
      final r = detector.detect([
        ch('FITLIFE SPOR SALONU', 750, 2),
        ch('FITLIFE SPOR SALONU', 750, 32),
        ch('FITLIFE SPOR SALONU', 750, 62),
      ], now: now);
      expect(r.map((c) => c.name).toSet(), {'Fitlife Spor Salonu'});
      expect(r.first.cycle, BillingCycle.monthly);
      expect(r.last.renewalDate, DateTime(2026, 12, 5));
    });

    test('irregular shopping is not a subscription', () {
      final r = detector.detect([ch('TRENDYOL', 849.9, 6), ch('TRENDYOL', 120, 9), ch('MIGROS', 412, 21)], now: now);
      expect(r, isEmpty);
    });

    test('one charge from a known service is enough', () {
      final r = detector.detect([ch('AMAZON PRIME', 79, 4, known: 'Amazon Prime')], now: now);
      expect(r.single.name, 'Amazon Prime');
      expect(r.single.price, 79);
    });

    test('a merchant that stopped charging is ignored', () {
      final r = detector.detect([ch('OLD GYM', 500, 200), ch('OLD GYM', 500, 230)], now: now);
      expect(r, isEmpty);
    });
  });

  test('demo inbox: A + B + C find the hidden memberships', () async {
    final source = DemoEmailSource(now: now);
    const parser = RuleBasedReceiptParser();
    final names = <String>{};
    final charges = <ChargeEvent>[];
    for (final id in await source.findBillingMessageIds()) {
      final m = await source.getMessage(id);
      if (BankChargeParser.isBankSender(m)) {
        final c = bank.parseBankCharge(m);
        if (c != null) charges.add(c);
        continue;
      }
      final s = parser.parse(m);
      if (s != null) names.add(s.name);
    }
    names.addAll(detector.detect(charges, now: now).map((c) => c.name));
    expect(
      names,
      containsAll(['Amazon Prime', 'Trendyol Plus', 'Hepsiburada Premium', 'Apple Services', 'Fitlife Spor Salonu', 'Netflix']),
    );
    expect(names.any((n) => n.toUpperCase() == 'TRENDYOL' || n.toUpperCase() == 'MIGROS'), isFalse);
  });
}

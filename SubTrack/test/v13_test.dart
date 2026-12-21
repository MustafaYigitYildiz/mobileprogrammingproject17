import 'package:flutter_test/flutter_test.dart';
import 'package:subtrack/data/services/price_catalog.dart';
import 'package:subtrack/data/services/receipt_parser.dart';
import 'package:subtrack/models/billing_cycle.dart';
import 'package:subtrack/models/email_models.dart';

EmailMessage mail(String from, String subject, String body) =>
    EmailMessage(id: subject, fromName: '', fromEmail: from, subject: subject, date: DateTime(2026, 12, 19), body: body);

void main() {
  const parser = RuleBasedReceiptParser();

  group('Türkiye price catalogue', () {
    test('plan named in the email wins', () {
      final r = PriceCatalog.resolve('Netflix', planText: 'Standard plan', emailPrice: 15.49, emailCurrency: 'TRY')!;
      expect(r.price, 389.99);
      expect(r.plan, 'Standart');
    });
    test('old member price is mapped to today\'s price', () {
      final r = PriceCatalog.resolve('Amazon Prime', emailPrice: 69.90, emailCurrency: 'TRY')!;
      expect(r.price, 99.90);
    });
    test('wrong amount from an email falls back to the usual plan', () {
      final r = PriceCatalog.resolve('Hepsiburada Premium', emailPrice: 849.90, emailCurrency: 'TRY')!;
      expect(r.price, 69.90);
      expect(r.note, contains('Türkiye'));
    });
    test('yearly plan is recognised', () {
      final r = PriceCatalog.resolve('Hepsiburada Premium', planText: 'yıllık', emailPrice: 539, emailCurrency: 'TRY')!;
      expect(r.cycle, BillingCycle.yearly);
      expect(r.price, 539);
    });
    test('Turkish plan names with ö/ğ match', () {
      expect(PriceCatalog.resolve('Spotify Premium', planText: 'Öğrenci planı', emailCurrency: 'TRY')!.price, 60);
      expect(PriceCatalog.resolve('Netflix', planText: 'Özel', emailCurrency: 'TRY')!.price, 499.99);
    });
    test('services without a sure default keep the email price', () {
      expect(PriceCatalog.resolve('Xbox Game Pass', emailPrice: 300, emailCurrency: 'TRY'), isNull);
      expect(PriceCatalog.resolve('Unknown Gym', emailPrice: 750, emailCurrency: 'TRY'), isNull);
    });
    test('dollar receipts are not converted to Turkish prices', () {
      expect(PriceCatalog.resolve('Netflix', emailPrice: 15.49, emailCurrency: 'USD'), isNull);
    });
  });

  group('Advertising is ignored', () {
    test('Google One campaign with a price', () {
      expect(
        parser.parse(
          mail(
            'googleone-noreply@google.com',
            'Google One ile depolama alanını genişlet: aylık 37,99 TL',
            "2 TB'a kadar alan, aylık 37,99 TL'den başlayan fiyatlarla. Abonelikten çıkmak için tıklayın.",
          ),
        ),
        isNull,
      );
    });
    test('discount campaign', () {
      expect(parser.parse(mail('no-reply@spotify.com', 'Premium 3 ay %50 indirimli!', 'Sadece 57,50 TL. Hemen abone ol.')), isNull);
    });
    test('a real receipt is still read', () {
      expect(parser.parse(mail('no-reply@spotify.com', 'Spotify makbuzun', 'Premium Bireysel · Toplam: 115,00 TL')), isNotNull);
    });
  });

  group('Cancellations', () {
    test('"üyeliğin iptal edildi" is a cancellation', () {
      final c = parser.parse(mail('bilgi@hepsiburada.com', 'Premium üyeliğin iptal edildi', 'Hepsiburada Premium üyeliğin sona erdi.'))!;
      expect(c.isCancellation, isTrue);
      expect(c.name, 'Hepsiburada Premium');
    });
    test('English cancellation', () {
      final c = parser.parse(
        mail('microsoft-noreply@xbox.com', 'Your Xbox Game Pass membership has been cancelled', "We're sorry to see you go."),
      )!;
      expect(c.isCancellation, isTrue);
    });
    test('free trial ending is not a cancellation', () {
      final c = parser.parse(mail('noreply@youtube.com', 'Your YouTube Premium free trial ends on Jan 5', 'Your trial will end soon.'));
      expect(c?.isCancellation ?? false, isFalse);
    });
    test('receipt mentioning a cancellation policy stays a receipt', () {
      final c = parser.parse(
        mail(
          'info@account.netflix.com',
          'Your Netflix receipt',
          'Cancellation policy: you can cancel anytime. Standard plan · Total charged: 389,99 TL',
        ),
      )!;
      expect(c.isCancellation, isFalse);
    });
  });

  test('Prime Video emails count as Amazon Prime', () {
    final c = parser.parse(mail('no-reply@primevideo.com', 'Your Prime Video membership receipt', 'Total: 99,90 TL monthly membership'))!;
    expect(c.name, 'Amazon Prime');
  });
}

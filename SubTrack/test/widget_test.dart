import 'package:flutter_test/flutter_test.dart';
import 'package:subtrack/data/repositories/subscription_repository.dart';
import 'package:subtrack/data/services/gmail_service.dart';
import 'package:subtrack/data/services/receipt_parser.dart';
import 'package:subtrack/models/billing_cycle.dart';
import 'package:subtrack/models/category.dart';
import 'package:subtrack/models/email_models.dart';

EmailMessage mail(String from, String subject, String body, {String name = ''}) =>
    EmailMessage(id: subject, fromName: name, fromEmail: from, subject: subject, date: DateTime(2026, 11, 1), body: body);

void main() {
  const parser = RuleBasedReceiptParser();

  group('ReceiptParser', () {
    test('reads a Netflix receipt', () {
      final c = parser.parse(
        mail(
          'info@account.netflix.com',
          'Your Netflix receipt',
          'Standard plan · Monthly subscription\nTotal charged: \$15.49\nYour subscription renews on November 9, 2026.',
        ),
      )!;
      expect(c.name, 'Netflix');
      expect(c.price, 15.49);
      expect(c.currency, 'USD');
      expect(c.cycle, BillingCycle.monthly);
      expect(c.categoryId, Category.films);
      expect(c.renewalDate, DateTime(2026, 11, 9));
      expect(c.plan, 'Standard plan');
      expect(c.tmdbProviderId, 8);
    });

    test('reads a Turkish receipt in lira', () {
      final c = parser.parse(
        mail(
          'bilgi@exxen.com',
          'Exxen üyelik ödemeniz alındı',
          'Exxen aylık üyelik ödemeniz alındı.\nToplam tutar: ₺199,90\nÜyeliğiniz 30.11.2026 tarihinde yenilenecektir.',
        ),
      )!;
      expect(c.name, 'Exxen');
      expect(c.price, 199.90);
      expect(c.currency, 'TRY');
      expect(c.renewalDate, DateTime(2026, 11, 30));
    });

    test('detects yearly plans', () {
      final c = parser.parse(mail('no-reply@strava.com', 'Your Strava receipt', 'Annual subscription\nTotal charged: \$79.99'))!;
      expect(c.cycle, BillingCycle.yearly);
      expect(c.categoryId, Category.sports);
    });

    test('detects free plans', () {
      final c = parser.parse(mail('hello@duolingo.com', 'Welcome to your free plan', "You're on the Duolingo free plan."))!;
      expect(c.isFree, isTrue);
      expect(c.price, isNull);
    });

    test('ignores newsletters and one-off orders', () {
      expect(parser.parse(mail('info@mailer.netflix.com', 'New on Netflix this week', 'Top picks for you')), isNull);
      expect(parser.parse(mail('auto-confirm@amazon.com', 'Your order of USB-C cable', 'Order total: \$12.99')), isNull);
    });

    test('parses number formats', () {
      expect(RuleBasedReceiptParser.parseNumber('1.234,56'), 1234.56);
      expect(RuleBasedReceiptParser.parseNumber('1,234.56'), 1234.56);
      expect(RuleBasedReceiptParser.parseNumber('149,99'), 149.99);
      expect(RuleBasedReceiptParser.parseNumber('15.49'), 15.49);
      expect(RuleBasedReceiptParser.parseNumber('59'), 59);
    });

    test('parses dates in several formats', () {
      expect(RuleBasedReceiptParser.parseDate('renews on 2026-12-01'), DateTime(2026, 12, 1));
      expect(RuleBasedReceiptParser.parseDate('next billing: 9 Kasım 2026'), DateTime(2026, 11, 9));
      expect(RuleBasedReceiptParser.parseDate('Dec 1st, 2026'), DateTime(2026, 12, 1));
    });
  });

  group('Amazon: product orders are not the Prime price', () {
    test('Prime membership receipt is detected with its own price', () {
      final c = parser.parse(
        mail(
          'uyelik@amazon.com.tr',
          'Amazon Prime üyeliğiniz yenilendi',
          'Amazon Prime üyelik ücretiniz: 79,00 TL\nAylık üyeliğiniz 07.12.2026 tarihinde yenilenecektir.',
        ),
      )!;
      expect(c.name, 'Amazon Prime');
      expect(c.price, 79.0);
      expect(c.currency, 'TRY');
    });

    test('order confirmation from a Prime member is ignored', () {
      expect(
        parser.parse(
          mail(
            'siparis@amazon.com.tr',
            'Siparişiniz alındı',
            'Prime üyesi olarak ücretsiz kargo kazandınız.\nÜrün: Kulaklık\nSipariş toplamı: 849,90 TL',
          ),
        ),
        isNull,
      );
      expect(
        parser.parse(mail('shipment-tracking@amazon.com', 'Your Amazon.com order has shipped', 'Prime delivery. Order total: \$89.99')),
        isNull,
      );
    });

    test('food delivery and marketplace orders are never subscriptions', () {
      expect(parser.parse(mail('infotrendyolgo@mail.trendyolgo.com', 'Yemek Siparişini Aldık 🍔', 'Toplam: 325,00 TL')), isNull);
      expect(
        parser.parse(mail('otomatik-onay@amazon.com.tr', 'Sipariş edildi: "LEGO Technic Fast and..."', 'Sipariş toplamı: 4.829,05 TL')),
        isNull,
      );
      expect(parser.parse(mail('noreply@yemeksepeti.com', 'Your receipt', 'Total charged: 289,90 TL monthly plan')), isNull);
      expect(RuleBasedReceiptParser.isOrderSubject('Yemek Siparişini Aldık 🍔'), isTrue);
      expect(RuleBasedReceiptParser.isOrderSubject('Your Netflix receipt'), isFalse);
      expect(RuleBasedReceiptParser.isOrderSubject('Amazon Prime üyeliğiniz yenilendi'), isFalse);
    });

    test('Trendyol Plus membership is still recognised', () {
      final c = parser.parse(mail('bilgi@trendyol.com', 'Trendyol Plus üyeliğiniz yenilendi', 'Plus üyelik ücretiniz: 59,99 TL'))!;
      expect(c.name, 'Trendyol Plus');
      expect(c.price, 59.99);
    });

    test('an outlier price does not replace the usual price', () {
      SubscriptionCandidate cand(String id, double price, int day) => SubscriptionCandidate(
        serviceKey: 'amazon prime',
        name: 'Amazon Prime',
        price: price,
        currency: 'TRY',
        cycle: BillingCycle.monthly,
        categoryId: Category.films,
        senderEmail: 'x@amazon.com.tr',
        messageId: id,
        emailDate: DateTime(2026, 11, day),
        subject: 's',
      );
      final picked = SubscriptionRepository.pickPriced([cand('a', 849.90, 5), cand('b', 79, 4), cand('c', 79, 3), cand('d', 79, 2)]);
      expect(picked.price, 79);
    });
  });

  group('BillingCycle', () {
    test('adds months safely', () {
      expect(BillingCycle.monthly.addTo(DateTime(2026, 1, 31)), DateTime(2026, 2, 28));
      expect(BillingCycle.yearly.addTo(DateTime(2028, 2, 29)), DateTime(2029, 2, 28));
      expect(BillingCycle.weekly.addTo(DateTime(2026, 12, 29)), DateTime(2027, 1, 5));
    });

    test('monthly cost factors', () {
      expect(12 * BillingCycle.yearly.monthlyFactor, closeTo(1, 1e-9));
      expect(BillingCycle.weekly.monthlyFactor, closeTo(4.333, 0.001));
    });
  });

  group('Demo inbox', () {
    test('finds the expected subscriptions and skips noise', () async {
      final source = DemoEmailSource(now: DateTime(2026, 11, 7));
      final ids = await source.findBillingMessageIds();
      final found = <String>{};
      for (final id in ids) {
        final c = parser.parse(await source.getMessage(id));
        if (c != null) found.add(c.name);
      }
      expect(
        found,
        containsAll(['Netflix', 'Disney+', 'MUBI', 'Spotify Premium', 'Xbox Game Pass', 'Coursera Plus', 'Duolingo', 'Exxen', 'Strava']),
      );
      expect(found.length, 14); // + Hepsiburada Premium (approach A)
    });
  });

  group('Gmail helpers', () {
    test('parses From header', () {
      expect(GmailService.parseFrom('Netflix <info@account.netflix.com>'), ('Netflix', 'info@account.netflix.com'));
      expect(GmailService.parseFrom('"Spotify" <no-reply@spotify.com>'), ('Spotify', 'no-reply@spotify.com'));
    });

    test('strips html', () {
      expect(GmailService.stripHtml('<p>Total:&nbsp;<b>&#36;15.49</b></p><style>x{}</style>').trim(), r'Total: $15.49');
    });
  });
}

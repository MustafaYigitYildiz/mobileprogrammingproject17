import 'package:flutter_test/flutter_test.dart';
import 'package:subtrack/data/services/receipt_parser.dart';
import 'package:subtrack/models/email_models.dart';

EmailMessage mail(String from, String subject, String body) =>
    EmailMessage(id: subject, fromName: 'Coursera', fromEmail: from, subject: subject, date: DateTime(2026, 12, 19), body: body);

void main() {
  const parser = RuleBasedReceiptParser();

  group('v1.4: notifications are not payments', () {
    test('Coursera course update mentioning Coursera Plus', () {
      expect(
        parser.parse(
          mail(
            'no-reply@coursera.org',
            'Your Coursera Plus learning plan for this week',
            'New courses are available in your subscription. Keep learning!',
          ),
        ),
        isNull,
      );
    });
    test('Coursera reminder with a price but no payment', () {
      expect(
        parser.parse(
          mail(
            'no-reply@coursera.org',
            'Come back to Coursera Plus',
            r'Your subscription ended. Restart Coursera Plus for $59/month and keep learning.',
          ),
        ),
        anyOf(isNull, predicate<SubscriptionCandidate>((c) => c.isCancellation)),
      );
    });
    test('real Coursera receipt is still read', () {
      final c = parser.parse(
        mail('no-reply@coursera.org', 'Your Coursera receipt', r'Coursera Plus · Monthly subscription. Total charged: $59.00'),
      )!;
      expect(c.price, 59.0);
      expect(c.isCancellation, isFalse);
    });
    test('Turkish payment wording counts', () {
      final c = parser.parse(mail('no-reply@coursera.org', 'Coursera Plus aboneliğin yenilendi', 'Kartından 1.999,00 TL tahsil edildi.'))!;
      expect(c.price, 1999.0);
    });
    test('free plans still work without a payment', () {
      final c = parser.parse(mail('hello@duolingo.com', 'Welcome to your free plan', "You're on the Duolingo free plan."))!;
      expect(c.isFree, isTrue);
    });
  });
}

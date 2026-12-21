import 'billing_cycle.dart';

/// A simplified email as returned by the Gmail API (or the demo inbox).
class EmailMessage {
  final String id;
  final String fromName;
  final String fromEmail;
  final String subject;
  final DateTime date;
  final String body;

  const EmailMessage({
    required this.id,
    required this.fromName,
    required this.fromEmail,
    required this.subject,
    required this.date,
    required this.body,
  });

  String get fromDomain {
    final at = fromEmail.lastIndexOf('@');
    return at == -1 ? '' : fromEmail.substring(at + 1).toLowerCase();
  }
}

/// What the receipt parser understood from one email.
class SubscriptionCandidate {
  final String serviceKey;
  final String name;
  final String? plan;
  final double? price;
  final String currency;
  final BillingCycle cycle;
  final String categoryId;
  final DateTime? renewalDate;
  final String senderEmail;
  final String? accountUrl;
  final int? tmdbProviderId;
  final String messageId;
  final DateTime emailDate;
  final String subject;
  final bool isFree;

  /// "Your membership has been cancelled / sona erdi" email.
  final bool isCancellation;

  const SubscriptionCandidate({
    required this.serviceKey,
    required this.name,
    this.plan,
    this.price,
    required this.currency,
    required this.cycle,
    required this.categoryId,
    this.renewalDate,
    required this.senderEmail,
    this.accountUrl,
    this.tmdbProviderId,
    required this.messageId,
    required this.emailDate,
    required this.subject,
    this.isFree = false,
    this.isCancellation = false,
  });
}

/// One charge seen in a bank email, a bank notification or a plain receipt
/// without subscription wording. Recurring charges become subscriptions.
class ChargeEvent {
  /// Normalised merchant, e.g. "AMAZON PRIME" or "PAYTR*SPORSALONU".
  final String merchant;
  final double amount;
  final String currency;
  final DateTime date;
  final String messageId;
  final String subject;

  /// Known service the merchant maps to (e.g. "Amazon Prime"), if any.
  final String? knownName;

  /// 'bank', 'notification' or 'receipt'.
  final String source;

  const ChargeEvent({
    required this.merchant,
    required this.amount,
    required this.currency,
    required this.date,
    required this.messageId,
    required this.subject,
    this.knownName,
    required this.source,
  });
}

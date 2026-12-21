/// One billing email that belongs to a subscription.
class Receipt {
  final String messageId;
  final String subscriptionId;
  final DateTime date;
  final double? amount;
  final String? currency;
  final String subject;

  const Receipt({
    required this.messageId,
    required this.subscriptionId,
    required this.date,
    this.amount,
    this.currency,
    required this.subject,
  });

  Map<String, Object?> toMap() => {
    'message_id': messageId,
    'subscription_id': subscriptionId,
    'date': date.millisecondsSinceEpoch,
    'amount': amount,
    'currency': currency,
    'subject': subject,
  };

  factory Receipt.fromMap(Map<String, Object?> m) => Receipt(
    messageId: m['message_id'] as String,
    subscriptionId: m['subscription_id'] as String,
    date: DateTime.fromMillisecondsSinceEpoch(m['date'] as int),
    amount: (m['amount'] as num?)?.toDouble(),
    currency: m['currency'] as String?,
    subject: m['subject'] as String,
  );
}

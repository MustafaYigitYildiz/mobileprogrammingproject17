import 'billing_cycle.dart';

enum SubscriptionStatus { active, cancelled }

enum SubscriptionSource { gmail, manual }

/// One subscription the user pays for (or uses for free).
class Subscription {
  final String id;

  /// Normalised service name used to merge receipts from repeated scans.
  final String serviceKey;
  final String name;
  final String? plan;

  /// null or 0 means free.
  final double? price;
  final String currency;
  final BillingCycle cycle;
  final String categoryId;

  /// true once the user picked a category, so rescans never overwrite it.
  final bool categoryLocked;
  final DateTime? nextRenewal;
  final SubscriptionStatus status;
  final SubscriptionSource source;
  final String? senderEmail;
  final String? accountUrl;
  final int? tmdbProviderId;
  final DateTime? firstDetected;
  final int receiptCount;
  final bool remindEnabled;
  final int remindDaysBefore;
  final String? notes;

  /// Where the price comes from, e.g. "Current Türkiye price · Standart plan".
  final String? priceNote;

  /// true once the user edited price/name/cycle, so rescans keep their values.
  final bool userEdited;
  final DateTime createdAt;
  final DateTime updatedAt;

  const Subscription({
    required this.id,
    required this.serviceKey,
    required this.name,
    this.plan,
    this.price,
    required this.currency,
    this.cycle = BillingCycle.monthly,
    required this.categoryId,
    this.categoryLocked = false,
    this.nextRenewal,
    this.status = SubscriptionStatus.active,
    this.source = SubscriptionSource.manual,
    this.senderEmail,
    this.accountUrl,
    this.tmdbProviderId,
    this.firstDetected,
    this.receiptCount = 0,
    this.remindEnabled = true,
    this.remindDaysBefore = 1,
    this.notes,
    this.priceNote,
    this.userEdited = false,
    required this.createdAt,
    required this.updatedAt,
  });

  bool get isFree => price == null || price == 0;
  bool get isActive => status == SubscriptionStatus.active;

  double get monthlyCost => isFree ? 0 : price! * cycle.monthlyFactor;
  double get yearlyCost => isFree ? 0 : price! * cycle.yearlyFactor;

  /// Whole days from today until the next renewal (0 = today), or null.
  int? daysUntilRenewal([DateTime? now]) {
    if (nextRenewal == null) return null;
    final n = now ?? DateTime.now();
    final today = DateTime(n.year, n.month, n.day);
    final r = DateTime(nextRenewal!.year, nextRenewal!.month, nextRenewal!.day);
    return r.difference(today).inDays;
  }

  bool renewsWithin(int days, [DateTime? now]) {
    final d = daysUntilRenewal(now);
    return d != null && d >= 0 && d <= days;
  }

  Subscription copyWith({
    String? name,
    Object? plan = _keep,
    Object? price = _keep,
    String? currency,
    BillingCycle? cycle,
    String? categoryId,
    bool? categoryLocked,
    Object? nextRenewal = _keep,
    SubscriptionStatus? status,
    Object? senderEmail = _keep,
    Object? accountUrl = _keep,
    Object? tmdbProviderId = _keep,
    Object? firstDetected = _keep,
    int? receiptCount,
    bool? remindEnabled,
    int? remindDaysBefore,
    Object? notes = _keep,
    Object? priceNote = _keep,
    bool? userEdited,
    DateTime? updatedAt,
  }) {
    return Subscription(
      id: id,
      serviceKey: serviceKey,
      name: name ?? this.name,
      plan: plan == _keep ? this.plan : plan as String?,
      price: price == _keep ? this.price : price as double?,
      currency: currency ?? this.currency,
      cycle: cycle ?? this.cycle,
      categoryId: categoryId ?? this.categoryId,
      categoryLocked: categoryLocked ?? this.categoryLocked,
      nextRenewal: nextRenewal == _keep ? this.nextRenewal : nextRenewal as DateTime?,
      status: status ?? this.status,
      source: source,
      senderEmail: senderEmail == _keep ? this.senderEmail : senderEmail as String?,
      accountUrl: accountUrl == _keep ? this.accountUrl : accountUrl as String?,
      tmdbProviderId: tmdbProviderId == _keep ? this.tmdbProviderId : tmdbProviderId as int?,
      firstDetected: firstDetected == _keep ? this.firstDetected : firstDetected as DateTime?,
      receiptCount: receiptCount ?? this.receiptCount,
      remindEnabled: remindEnabled ?? this.remindEnabled,
      remindDaysBefore: remindDaysBefore ?? this.remindDaysBefore,
      notes: notes == _keep ? this.notes : notes as String?,
      priceNote: priceNote == _keep ? this.priceNote : priceNote as String?,
      userEdited: userEdited ?? this.userEdited,
      createdAt: createdAt,
      updatedAt: updatedAt ?? DateTime.now(),
    );
  }

  Map<String, Object?> toMap() => {
    'id': id,
    'service_key': serviceKey,
    'name': name,
    'plan': plan,
    'price': price,
    'currency': currency,
    'cycle': cycle.name,
    'category_id': categoryId,
    'category_locked': categoryLocked ? 1 : 0,
    'next_renewal': nextRenewal?.millisecondsSinceEpoch,
    'status': status.name,
    'source': source.name,
    'sender_email': senderEmail,
    'account_url': accountUrl,
    'tmdb_provider_id': tmdbProviderId,
    'first_detected': firstDetected?.millisecondsSinceEpoch,
    'receipt_count': receiptCount,
    'remind_enabled': remindEnabled ? 1 : 0,
    'remind_days_before': remindDaysBefore,
    'notes': notes,
    'price_note': priceNote,
    'user_edited': userEdited ? 1 : 0,
    'created_at': createdAt.millisecondsSinceEpoch,
    'updated_at': updatedAt.millisecondsSinceEpoch,
  };

  factory Subscription.fromMap(Map<String, Object?> m) {
    DateTime? date(String k) => m[k] == null ? null : DateTime.fromMillisecondsSinceEpoch(m[k] as int);
    return Subscription(
      id: m['id'] as String,
      serviceKey: m['service_key'] as String,
      name: m['name'] as String,
      plan: m['plan'] as String?,
      price: (m['price'] as num?)?.toDouble(),
      currency: m['currency'] as String,
      cycle: BillingCycle.fromName(m['cycle'] as String?),
      categoryId: m['category_id'] as String,
      categoryLocked: (m['category_locked'] as int) == 1,
      nextRenewal: date('next_renewal'),
      status: SubscriptionStatus.values.firstWhere((s) => s.name == m['status'], orElse: () => SubscriptionStatus.active),
      source: SubscriptionSource.values.firstWhere((s) => s.name == m['source'], orElse: () => SubscriptionSource.manual),
      senderEmail: m['sender_email'] as String?,
      accountUrl: m['account_url'] as String?,
      tmdbProviderId: m['tmdb_provider_id'] as int?,
      firstDetected: date('first_detected'),
      receiptCount: m['receipt_count'] as int,
      remindEnabled: (m['remind_enabled'] as int) == 1,
      remindDaysBefore: m['remind_days_before'] as int,
      notes: m['notes'] as String?,
      priceNote: m['price_note'] as String?,
      userEdited: (m['user_edited'] as int) == 1,
      createdAt: date('created_at')!,
      updatedAt: date('updated_at')!,
    );
  }
}

const Object _keep = Object();

/// Normalises a service name: "Spotify Premium " -> "spotify premium".
String serviceKeyFor(String name) => name.toLowerCase().replaceAll(RegExp(r'[^a-z0-9ğüşıöç+]+'), ' ').trim();

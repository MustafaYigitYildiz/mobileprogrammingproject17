# SubTrack · v1.4

Android app (Flutter + Dart) that finds every paid and free subscription in your Gmail inbox,
groups them by category, warns you **one day before each charge**, and shows which films and
series two of your streaming services have in common.

## Features
- **Gmail scan** (read-only OAuth 2.0): detects receipts in English and Turkish, with price,
  currency, billing cycle, plan and renewal date, all parsed on the phone.
- **List / Categories** views, filters (All · Paid · Free · Renewing soon), sorting and search.
- **Monthly spend** total converted into your currency (free ECB rates).
- **Renewal reminders** at 09:00 one day before each renewal (1/2/3/7 days configurable).
  They survive reboots, and tapping one opens the subscription.
- **Content overlap** between two streaming services (TMDB + JustWatch data).
- Add / edit manually, custom categories, billing history, mark as cancelled with undo.
- Light and dark theme, sound and vibration feedback, large-font and TalkBack support.
- Works fully offline after the scan. Data stays in an on-device SQLite database.

### Smarter detection (v1.1 – v1.4)
- **Per-service Gmail searches** so order e-mails never crowd out membership e-mails.
- **Bank card-spending e-mails** (Garanti BBVA, İş Bankası, Akbank, …) and an optional
  **bank-notification reader** (Android notification access) find charges a merchant never e-mails.
- **Recurring-charge detection**: the same merchant charging a similar amount every
  week / month / year becomes a subscription.
- **Only real payments count**: an e-mail needs an amount *and* payment wording; notifications,
  course updates and adverts (Promotions / Social tabs, campaign wording) are ignored.
- **Cancelled subscriptions are removed** after a full rescan ("üyeliğin iptal edildi" e-mails,
  or services that stopped sending receipts). A new receipt brings them back.
- **Current Türkiye list prices** for well-known services (Netflix, Spotify, Amazon Prime,
  Hepsiburada Premium, …), updatable via a hosted JSON (`PRICE_CATALOG_URL`).
- Prime Video is merged into Amazon Prime; scans never hang (timeouts, live search progress).

## Run
Open this folder in Android Studio and press **Run**, or:

```bash
flutter run
```

Without configuration the app uses a **demo inbox**. To scan your real Gmail and get real
catalogue data, follow [SETUP.md](SETUP.md). Everything is free.

## Architecture: MVVM + Repository
```
lib/
  main.dart                    app start, providers, notification taps, weekly auto-scan
  core/                        theme (style guide), formatters, sounds, routes, secrets
  models/                      Subscription, Category, BillingCycle, Receipt, Email, Overlap
  data/services/               GoogleAuthService, GmailService (+ demo inbox), ReceiptParser,
                               KnownServices, LocalDatabase (sqflite), NotificationService,
                               TmdbCatalogService (+ demo), CurrencyService, SettingsStore,
                               BankChargeParser, RecurringDetector, PriceCatalog,
                               NotificationReader (Kotlin notification listener bridge)
  data/repositories/           SubscriptionRepository (merges scans with user edits)
  viewmodels/                  Auth, Scan, SubscriptionList, Settings, Overlap (ChangeNotifier)
  views/screens/               the 10 Figma screens + search
  views/widgets/               shared components from the style guide
test/                          parser, billing-cycle, demo-inbox and Gmail helper tests
tool/generate_assets.py        downloads Inter and synthesises the UI sounds
```

## Tests
```bash
flutter test
```

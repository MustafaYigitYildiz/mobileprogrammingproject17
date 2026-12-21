import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'core/feedback.dart';
import 'core/routes.dart';
import 'core/secrets.dart';
import 'core/theme.dart';
import 'data/repositories/subscription_repository.dart';
import 'data/services/catalog_service.dart';
import 'data/services/currency_service.dart';
import 'data/services/google_auth_service.dart';
import 'data/services/local_database.dart';
import 'data/services/notification_service.dart';
import 'data/services/price_catalog.dart';
import 'data/services/settings_store.dart';
import 'viewmodels/auth_vm.dart';
import 'viewmodels/scan_vm.dart';
import 'viewmodels/settings_vm.dart';
import 'viewmodels/subscription_list_vm.dart';
import 'views/screens/home_screen.dart';
import 'views/screens/subscription_detail_screen.dart';
import 'views/screens/welcome_screen.dart';

final navigatorKey = GlobalKey<NavigatorState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);

  final settings = await SettingsStore.load();
  final db = await LocalDatabase.open();
  final repo = SubscriptionRepository(db);
  final notifications = NotificationService(settings);
  try {
    await notifications.init();
  } catch (e) {
    debugPrint('Notifications unavailable: $e');
  }
  final currency = CurrencyService(settings);
  await currency.load().timeout(const Duration(seconds: 4), onTimeout: () {});

  final list = SubscriptionListViewModel(repo, notifications, currency, settings);
  await PriceCatalog.refresh(settings).timeout(const Duration(seconds: 9), onTimeout: () {});
  await list.load();
  unawaited(list.rescheduleReminders().catchError((_) {}));

  final auth = AuthViewModel(GoogleAuthService(), settings);
  final settingsVm = SettingsViewModel(settings, notifications, currency, list);
  final CatalogSource catalog = Secrets.hasTmdbKey ? TmdbCatalogService(settings) : DemoCatalogService();
  Sfx.enabled = settings.soundsEnabled;
  unawaited(Sfx.init());

  runApp(
    MultiProvider(
      providers: [
        Provider.value(value: settings),
        Provider.value(value: notifications),
        Provider.value(value: catalog),
        ChangeNotifierProvider.value(value: list),
        ChangeNotifierProvider.value(value: auth),
        ChangeNotifierProvider.value(value: settingsVm),
      ],
      child: SubTrackApp(startOnHome: settings.onboarded),
    ),
  );
}

class SubTrackApp extends StatefulWidget {
  const SubTrackApp({super.key, required this.startOnHome});

  final bool startOnHome;

  @override
  State<SubTrackApp> createState() => _SubTrackAppState();
}

class _SubTrackAppState extends State<SubTrackApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final notifications = context.read<NotificationService>();
    notifications.onOpen = _openSubscription;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final launchId = notifications.launchSubscriptionId;
      if (launchId != null) _openSubscription(launchId);
      context.read<SettingsViewModel>().refreshNotificationAccess();
      await context.read<AuthViewModel>().restore();
      _autoScanIfDue();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Back from the background: renewals may have passed overnight.
    if (state == AppLifecycleState.resumed) {
      context.read<SettingsViewModel>().refreshNotificationAccess();
      final list = context.read<SubscriptionListViewModel>();
      list.load().then((_) => list.rescheduleReminders()).catchError((_) {});
    }
  }

  void _openSubscription(String id) {
    final list = context.read<SubscriptionListViewModel>();
    if (list.byId(id) == null) return;
    navigatorKey.currentState?.push(AppRoutes.slide(SubscriptionDetailScreen(subscriptionId: id)));
  }

  /// Settings → "Auto-scan every week": quietly checks for new receipts.
  Future<void> _autoScanIfDue() async {
    final settings = context.read<SettingsStore>();
    final auth = context.read<AuthViewModel>();
    final list = context.read<SubscriptionListViewModel>();
    final source = auth.backgroundEmailSource; // silent: no Google screen at launch
    if (!settings.autoScanWeekly || source == null) return;
    final last = settings.lastScan;
    if (last != null && DateTime.now().difference(last) < const Duration(days: 7)) return;
    await ScanViewModel.quickSync(source: source, list: list, settings: settings);
  }

  @override
  Widget build(BuildContext context) {
    final themeMode = context.select<SettingsViewModel, ThemeMode>((s) => s.themeMode);
    return MaterialApp(
      navigatorKey: navigatorKey,
      title: 'SubTrack',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(Brightness.light),
      darkTheme: buildTheme(Brightness.dark),
      themeMode: themeMode,
      builder: (context, child) {
        final dark = Theme.of(context).brightness == Brightness.dark;
        final mq = MediaQuery.of(context);
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: SystemUiOverlayStyle(
            statusBarColor: Colors.transparent,
            statusBarIconBrightness: dark ? Brightness.light : Brightness.dark,
            statusBarBrightness: dark ? Brightness.dark : Brightness.light,
            systemNavigationBarColor: Colors.transparent,
            systemNavigationBarIconBrightness: dark ? Brightness.light : Brightness.dark,
          ),
          // Large system font sizes are supported up to 200 %.
          child: MediaQuery(
            data: mq.copyWith(textScaler: mq.textScaler.clamp(maxScaleFactor: 2.0)),
            child: child!,
          ),
        );
      },
      home: widget.startOnHome ? const HomeScreen() : const WelcomeScreen(),
    );
  }
}

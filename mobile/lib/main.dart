import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'core/app_language.dart';
import 'core/app_theme.dart';
import 'services/api_config.dart';
import 'services/auth_service.dart';
import 'services/foodstock_api_client.dart';
import 'services/image_preload.dart';
import 'services/offline_cache.dart';
import 'services/outbox.dart';
import 'ui/home_page.dart';
import 'ui/inventory_list.dart';
import 'ui/login_page.dart';
import 'ui/scan_page.dart';
import 'ui/settings_page.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Vor dem ersten Bild laden, sonst blitzt die App beim Start hell auf.
  try {
    await AppTheme.load();
  } catch (e) {
    debugPrint('Darstellung nicht lesbar: $e');
  }
  await AppLanguage.load();
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  runApp(const FoodStockApp());
}

class FoodStockApp extends StatefulWidget {
  const FoodStockApp({super.key});
  @override
  State<FoodStockApp> createState() => _FoodStockAppState();
}

class _FoodStockAppState extends State<FoodStockApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    AppLanguage.current.addListener(_languageChanged);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    AppLanguage.current.removeListener(_languageChanged);
    super.dispose();
  }

  @override
  void didChangeLocales(List<Locale>? locales) {
    if (AppLanguage.chosen.value == null) AppLanguage.apply();
  }

  /// Die Texte kommen nicht über den [BuildContext], sonst hätten die Dienste keine. Deshalb baut
  /// sich nach dem Umschalten alles neu, auch Seiten unter der offenen. Eingaben bleiben stehen.
  void _languageChanged() {
    void rebuild(Element element) {
      element.markNeedsBuild();
      element.visitChildren(rebuild);
    }

    setState(() {});
    context.visitChildElements(rebuild);
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder(
      valueListenable: AppTheme.mode,
      builder: (context, mode, _) => MaterialApp(
        title: ApiConfig.appName,
        debugShowCheckedModeBanner: false,
        locale: AppLanguage.material(AppLanguage.current.value),
        supportedLocales: AppLanguage.all.map(AppLanguage.material),
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        themeMode: mode,
        // Symbole in Status- und Navigationsleiste passend zum Hintergrund.
        builder: (context, child) {
          final dark = Theme.of(context).brightness == Brightness.dark;
          return AnnotatedRegion<SystemUiOverlayStyle>(
            value: (dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark).copyWith(
              statusBarColor: Colors.transparent,
              systemNavigationBarColor: Theme.of(context).colorScheme.surfaceContainer,
              systemNavigationBarIconBrightness: dark ? Brightness.light : Brightness.dark,
            ),
            child: child!,
          );
        },
        home: const AuthGate(),
      ),
    );
  }
}

/// Entscheidet beim Start zwischen Anmeldung, Wiederverbinden und App.
class AuthGate extends StatefulWidget {
  const AuthGate({super.key});
  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  final _auth = AuthService();
  SessionCheck? _session;

  @override
  void initState() {
    super.initState();
    FoodStockApiClient().onUnauthorized = _expired;
    _bootstrap();
  }

  /// Der Server hat den Token während der Nutzung abgelehnt.
  Future<void> _expired() async {
    if (!mounted || _session?.state != SessionState.valid) return;
    setState(
      () => _session = SessionCheck(SessionState.expired, message: () => l10n.sessionExpired),
    );
    // Eine offene Seite würde die Anmeldung verdecken und zeigt nur noch Altes.
    Navigator.of(context).popUntil((route) => route.isFirst);
    await _auth.logout();
  }

  Future<void> _bootstrap() async {
    SessionCheck session;
    try {
      await ApiConfig.load();
      await _auth.loadToken();
      session = await _auth.checkSession();
    } catch (e) {
      session = SessionCheck(SessionState.none, message: () => l10n.savedLoginUnreadable(error: e));
    }
    if (mounted) setState(() => _session = session);
  }

  Future<void> _logout() async {
    // Ohne gültigen Token kommt das vom Wechsel der Adresse in den Einstellungen.
    final message = _auth.hasToken ? null : () => AuthService.otherServer;
    await _auth.logout();
    if (mounted) setState(() => _session = SessionCheck(SessionState.none, message: message));
  }

  @override
  Widget build(BuildContext context) {
    final session = _session;
    if (session == null) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    if (session.state == SessionState.valid) return MainNavigation(onLogout: _logout);
    return LoginPage(
      auth: _auth,
      initial: session,
      onEnter: () => setState(() => _session = const SessionCheck(SessionState.valid)),
    );
  }
}

class MainNavigation extends StatefulWidget {
  final VoidCallback onLogout;
  const MainNavigation({super.key, required this.onLogout});
  @override
  State<MainNavigation> createState() => _MainNavigationState();
}

class _MainNavigationState extends State<MainNavigation> {
  static const _retryEvery = Duration(minutes: 1);

  final _outbox = Outbox();
  final _api = FoodStockApiClient();
  int _index = 0;
  Timer? _retry;
  bool _visible = true, _loadingUser = false;
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
        onShow: () => _setVisible(true), onHide: () => _setVisible(false), onResume: _sync);
    _outbox.addListener(_updateRetry);
    _api.successes.addListener(_loadUser);
    unawaited(_outbox.cleanUp());
    _sync();
  }

  @override
  void dispose() {
    _retry?.cancel();
    _api.successes.removeListener(_loadUser);
    _outbox.removeListener(_updateRetry);
    _lifecycle.dispose();
    super.dispose();
  }

  /// Beim Start und bei jeder Rückkehr: senden, was wartet, und den Stand für
  /// die Zeit ohne Verbindung auffrischen. Im WLAN danach auch die Bilder.
  Future<void> _sync() async {
    await _outbox.flush();
    await OfflineCache.refresh();
    await ImagePreload.run();
  }

  void _setVisible(bool visible) {
    _visible = visible;
    _updateRetry();
  }

  /// Ein Timer läuft nur, solange die App zu sehen ist und etwas wartet.
  void _updateRetry() {
    if (_visible && _outbox.canSend) {
      _retry ??= Timer.periodic(_retryEvery, (_) => _outbox.flush());
    } else {
      _retry?.cancel();
      _retry = null;
    }
  }

  /// Nach einem Start ohne Verbindung ist die Rolle offen. Der Server ist
  /// wieder da, sobald irgendeine Anfrage gelingt.
  Future<void> _loadUser() async {
    if (_loadingUser || AuthService.user.value != null) return;
    _loadingUser = true;
    try {
      await AuthService().loadUser();
    } catch (e) {
      debugPrint('Rolle nicht geladen: $e'); // Die nächste gelungene Anfrage versucht es wieder.
    }
    _loadingUser = false;
  }

  static List<(IconData, String)> get _tabs => [
        (Icons.home_outlined, l10n.start),
        (Icons.qr_code_scanner, l10n.scan),
        (Icons.inventory_2_outlined, l10n.stock),
        (Icons.settings_outlined, l10n.options),
      ];

  void _open(int index) => setState(() => _index = index);

  // Jede Seite erfährt, ob sie sichtbar ist. Nur so ist die Kamera wirklich
  // aus, wenn ein anderer Tab offen ist.
  Widget _page(int i) {
    final active = i == _index;
    return switch (i) {
      0 => HomePage(active: active, onStock: () => _open(2)),
      1 => ScanPage(active: active, onNavigateToHome: () => _open(0)),
      2 => InventoryListPage(active: active),
      _ => SettingsPage(active: active, onLogout: widget.onLogout),
    };
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _index == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _open(0);
      },
      child: Scaffold(
        body: IndexedStack(index: _index, children: List.generate(_tabs.length, _page)),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _index,
          onDestinationSelected: _open,
          destinations: [for (final (icon, label) in _tabs) NavigationDestination(icon: Icon(icon), label: label)],
        ),
      ),
    );
  }
}

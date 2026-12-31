import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'services/api_config.dart';
import 'services/auth_service.dart';
import 'services/foodstock_api_client.dart';
import 'ui/expiring_list.dart';
import 'ui/home_page.dart';
import 'ui/inventory_list.dart';
import 'ui/login_page.dart';
import 'ui/product_list.dart';
import 'ui/scan_page.dart';
import 'ui/settings_page.dart';
import 'ui/shopping_list.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  runApp(const FoodStockApp());
}

class FoodStockApp extends StatelessWidget {
  const FoodStockApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'FoodStock Mobile',
      debugShowCheckedModeBanner: false,
      locale: const Locale('de'),
      supportedLocales: const [Locale('de')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: ThemeData(colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFFFF8C00))),
      home: const AuthGate(),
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
    if (_session?.state != SessionState.valid) return;
    setState(() => _session =
        const SessionCheck(SessionState.expired, message: 'Anmeldung abgelaufen. Bitte neu anmelden.'));
    await _auth.logout();
  }

  Future<void> _bootstrap() async {
    SessionCheck session;
    try {
      await ApiConfig.load();
      await _auth.loadToken();
      session = await _auth.checkSession();
    } catch (e) {
      session = SessionCheck(SessionState.none, message: 'Gespeicherte Anmeldung nicht lesbar: $e');
    }
    if (mounted) setState(() => _session = session);
  }

  Future<void> _logout() async {
    await _auth.logout();
    if (mounted) setState(() => _session = const SessionCheck(SessionState.none));
  }

  @override
  Widget build(BuildContext context) {
    final session = _session;
    if (session == null) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    if (session.state == SessionState.valid) return MainNavigation(onLogout: _logout);
    return LoginPage(
      auth: _auth,
      initial: session,
      onLoggedIn: () => setState(() => _session = const SessionCheck(SessionState.valid)),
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
  int _index = 0;

  static const _tabs = [
    (Icons.home_outlined, 'Start'),
    (Icons.qr_code_scanner, 'Scannen'),
    (Icons.inventory_2_outlined, 'Bestand'),
    (Icons.warning_amber_outlined, 'Ablauf'),
    (Icons.shopping_basket_outlined, 'Einkauf'),
    (Icons.category_outlined, 'Produkte'),
    (Icons.settings_outlined, 'Optionen'),
  ];

  void _open(int index) => setState(() => _index = index);

  // Jede Seite erfährt, ob sie sichtbar ist. Nur so ist die Kamera wirklich
  // aus, wenn ein anderer Tab offen ist.
  Widget _page(int i) {
    final active = i == _index;
    return switch (i) {
      0 => HomePage(active: active, onScan: () => _open(1)),
      1 => ScanPage(active: active, onNavigateToHome: () => _open(0)),
      2 => InventoryListPage(active: active),
      3 => ExpiringListPage(active: active),
      4 => ShoppingListPage(active: active),
      5 => ProductListPage(active: active),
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
        bottomNavigationBar: NavigationBarTheme(
          data: const NavigationBarThemeData(labelTextStyle: WidgetStatePropertyAll(TextStyle(fontSize: 11))),
          child: NavigationBar(
            selectedIndex: _index,
            onDestinationSelected: _open,
            destinations: [for (final (icon, label) in _tabs) NavigationDestination(icon: Icon(icon), label: label)],
          ),
        ),
      ),
    );
  }
}

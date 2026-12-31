import 'dart:developer' as developer;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'services/api_config.dart';
import 'services/auth_service.dart';
import 'services/foodstock_api_client.dart';
import 'ui/login_page.dart';
import 'ui/home_page.dart';
import 'ui/product_list.dart';
import 'ui/inventory_list.dart';
import 'ui/expiring_list.dart';
import 'ui/shopping_list.dart';
import 'ui/settings_page.dart';
import 'ui/scan_page.dart';
import 'models/user.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await ApiConfig.load();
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
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFFFF8C00),
          brightness: Brightness.light,
        ),
        useMaterial3: true,
        fontFamily: 'Roboto',
      ),
      home: const AuthGate(),
    );
  }
}

class AuthGate extends StatefulWidget {
  const AuthGate({super.key});
  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  final _auth = AuthService();
  bool _authed = false;
  bool _loading = true;
  bool _tokenPresentAfterLoad = false;

  @override
  void initState() {
    super.initState();
    _bootstrap();
  }

  Future<void> _bootstrap() async {
    developer.log('AUTH_DEBUG bootstrap_start', name: 'FoodStock.Auth');
    if (!ApiConfig.isConfigured) {
      if (mounted) setState(() => _loading = false);
      return;
    }
    try {
      await _auth.loadToken();
      _tokenPresentAfterLoad = _auth.hasToken;
      if (_tokenPresentAfterLoad) {
        final online = await FoodStockApiClient().healthProbe();
        if (!online) {
          _authed = false;
        } else {
          _authed = await _auth.verifyStoredToken().then((u) => u != null);
        }
      } else {
        _authed = false;
      }
    } catch (_) {
      _authed = false;
      try {
        await _auth.loadToken();
        _tokenPresentAfterLoad = _auth.hasToken;
      } catch (_) {
        _tokenPresentAfterLoad = false;
      }
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<(bool, String?)> _doLogin(String u, String p) async {
    final (ok, error) = await _auth.login(u, p);
    if (ok && mounted) setState(() => _authed = true);
    return (ok, error);
  }

  Future<User?> _restore() async {
    return await _auth.getCurrentUser();
  }

  void _logout() async {
    await _auth.logout();
    if (mounted) setState(() => _authed = false);
  }

  void _onLoginSuccess() {
    setState(() => _authed = true);
  }

  void _recheck() {
    _bootstrap();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (!ApiConfig.isConfigured) {
      return _SetupScreen(onConfigured: _recheck);
    }
    return _authed
        ? MainNavigation(onLogout: _logout)
        : LoginPage(
            onLogin: _doLogin,
            onRestoreSession: _restore,
            onLoginSuccess: _onLoginSuccess,
            initialMode: _tokenPresentAfterLoad ? LoginMode.savedOffline : LoginMode.normal,
          );
  }
}

class _SetupScreen extends StatelessWidget {
  final VoidCallback onConfigured;
  const _SetupScreen({required this.onConfigured});
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.settings, size: 64, color: Theme.of(context).colorScheme.primary),
                const SizedBox(height: 24),
                Text('FoodStock Mobile',
                    style: Theme.of(context).textTheme.headlineMedium,
                    textAlign: TextAlign.center),
                const SizedBox(height: 12),
                Text(
                  'Bitte richte zuerst die FoodStock Home URL in den Einstellungen ein.',
                  style: Theme.of(context).textTheme.bodyLarge,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 32),
                FilledButton.icon(
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => Scaffold(
                        appBar: AppBar(title: const Text('Einstellungen')),
                        body: SettingsPage(onLogout: () {}),
                      ),
                    ),
                  ).then((_) => onConfigured()),
                  icon: const Icon(Icons.settings),
                  label: const Text('Zu den Einstellungen'),
                ),
              ],
            ),
          ),
        ),
      ),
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
  int _currentIndex = 0;

  void _goToHome() {
    if (mounted) setState(() => _currentIndex = 0);
  }

  Widget _buildPage(_NavItem item) {
    if (item.label == 'Einstellungen') {
      return SettingsPage(onLogout: widget.onLogout);
    }
    if (item.label == 'Scannen') {
      return ScanPage(onNavigateToHome: _goToHome);
    }
    return item.page;
  }

  late final List<_NavItem> _items;

  @override
  void initState() {
    super.initState();
    _items = [
      _NavItem('Start', Icons.home_outlined, HomePage(onLogout: widget.onLogout)),
      _NavItem('Scannen', Icons.qr_code_scanner, ScanPage(onNavigateToHome: _goToHome)),
      _NavItem('Bestand', Icons.inventory_2_outlined, InventoryListPage()),
      _NavItem('Bald ablaufend', Icons.warning_amber_outlined, ExpiringListPage()),
      _NavItem('Einkaufsliste', Icons.shopping_basket_outlined, ShoppingListPage()),
      _NavItem('Produkte', Icons.inventory_2, ProductListPage()),
      _NavItem('Einstellungen', Icons.settings_outlined, SettingsPage(onLogout: widget.onLogout)),
    ];
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _currentIndex,
        children: _items.map((i) => _buildPage(i)).toList(),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: (i) => setState(() => _currentIndex = i),
        destinations: _items
            .map((i) => NavigationDestination(icon: Icon(i.icon), label: i.label))
            .toList(),
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
      ),
    );
  }
}

class _NavItem {
  final String label;
  final IconData icon;
  final Widget page;
  const _NavItem(this.label, this.icon, this.page);
}

class PlaceholderPage extends StatelessWidget {
  final String title;
  const PlaceholderPage(this.title, {super.key});
  @override
  Widget build(BuildContext context) {
    return Center(child: Text(title, style: Theme.of(context).textTheme.headlineSmall));
  }
}

import 'package:flutter/material.dart';

void main() {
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
      home: const MainNavigation(),
    );
  }
}

class MainNavigation extends StatefulWidget {
  const MainNavigation({super.key});

  @override
  State<MainNavigation> createState() => _MainNavigationState();
}

class _MainNavigationState extends State<MainNavigation> {
  int _currentIndex = 0;

  final List<_NavItem> _items = const [
    _NavItem('Start', Icons.home_outlined, HomePage()),
    _NavItem('Scannen', Icons.qr_code_scanner, PlaceholderPage('Scannen')),
    _NavItem('Bestand', Icons.inventory_2_outlined, PlaceholderPage('Bestand')),
    _NavItem('Bald ablaufend', Icons.warning_amber_outlined, PlaceholderPage('Bald ablaufend')),
    _NavItem('Einkaufsliste', Icons.shopping_basket_outlined, PlaceholderPage('Einkaufsliste')),
    _NavItem('Rezepte', Icons.menu_book_outlined, PlaceholderPage('Rezeptvorschläge')),
    _NavItem('Einstellungen', Icons.settings_outlined, PlaceholderPage('Einstellungen')),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _currentIndex,
        children: _items.map((i) => i.page).toList(),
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

class HomePage extends StatelessWidget {
  const HomePage({super.key});
  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.food_bank, size: 80, color: Theme.of(context).colorScheme.primary),
          const SizedBox(height: 24),
          Text('FoodStock Mobile', style: Theme.of(context).textTheme.headlineMedium, textAlign: TextAlign.center),
          const SizedBox(height: 8),
          Text('Haltbarkeit im Blick – einfach und schnell.', style: Theme.of(context).textTheme.bodyMedium, textAlign: TextAlign.center),
        ],
      ),
    );
  }
}

class PlaceholderPage extends StatelessWidget {
  final String title;
  const PlaceholderPage(this.title, {super.key});
  @override
  Widget build(BuildContext context) {
    return Center(child: Text(title, style: Theme.of(context).textTheme.headlineSmall));
  }
}

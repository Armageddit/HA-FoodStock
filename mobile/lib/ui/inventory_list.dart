import 'package:flutter/material.dart';

class InventoryListPage extends StatelessWidget {
  const InventoryListPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Bestand')),
      body: const Center(child: Text('Bestand — Phase 3')),
    );
  }
}

import 'package:flutter/material.dart';

class ExpiringListPage extends StatelessWidget {
  const ExpiringListPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Bald ablaufend')),
      body: const Center(child: Text('Bald ablaufend — Phase 3')),
    );
  }
}

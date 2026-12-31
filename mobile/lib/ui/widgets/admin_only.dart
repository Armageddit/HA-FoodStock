import 'package:flutter/material.dart';

import '../../services/auth_service.dart';

/// Zeigt [child] nur Administratoren. Solange die Rolle unbekannt ist, bleibt es verborgen.
class AdminOnly extends StatelessWidget {
  final Widget child;
  const AdminOnly({super.key, required this.child});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
        valueListenable: AuthService.user,
        child: child,
        builder: (_, _, child) => AuthService.isAdmin ? child! : const SizedBox.shrink(),
      );
}

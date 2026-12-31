# Auth 401 / Reconnect Analyse (nur Lesen)
- Commit: 463858a (master); uncommitted: lib/ui/login_page.dart, lib/main.dart, lib/core/app_version.dart (v0.0.32)
- auth_service.dart: verifyStoredToken löscht Token bei !=200 (401) → AuthGate → LoginPage(savedOffline)
- login_page.dart: _reconnect (health→/auth/me); Buttons: Wiederverbinden + Abmelden
- Ursache 401: Token ungültig/abgelaufen; kein Login-Änderung, nur Flow-Korrektur
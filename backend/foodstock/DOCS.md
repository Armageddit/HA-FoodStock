# FoodStock Test

Die Testversion läuft neben dem normalen FoodStock. Sie hat einen eigenen Namen, einen eigenen Port (8003) und eine eigene Datenbank. Dein normaler Bestand bleibt unberührt.

## Einmalig einrichten

1. **Datenbank anlegen:** Öffne die Konfiguration des TimescaleDB-Add-ons und trage unter `databases` zusätzlich `foodstock_test` ein. Den Eintrag `foodstock` lässt du stehen. Starte TimescaleDB danach neu. Das normale FoodStock verbindet sich von selbst wieder.
2. **Besitzer setzen:** Öffne in pgAdmin die Datenbank `foodstock_test`, dann **Properties**, und wähle als **Owner** `foodstock_app`.
3. **Testversion einstellen:** Öffne hier den Reiter **Konfiguration** und trage ein:
   - `database_password`: dasselbe Passwort wie beim normalen FoodStock
   - `jwt_secret`: ein neuer, zufälliger Wert mit mindestens 32 Zeichen, nicht derselbe wie beim normalen FoodStock
   - `initial_admin_password`: ein Passwort mit mindestens 12 Zeichen für die Testversion
4. **Starten.** Melde dich mit `admin` und diesem Passwort an. Lösche danach `initial_admin_password` wieder aus der Konfiguration und starte neu.

In der App trägst du als Server dieselbe Adresse wie sonst ein, aber mit `:8003` am Ende.

## Gut zu wissen

- Am Anfang ist die Testversion leer. Produkte und Bestand des normalen FoodStock werden nicht übernommen.
- Sensoren und Tagesmeldung gibt es nur beim normalen FoodStock. Im Protokoll der Testversion steht deshalb einmal „Zugriff verweigert“, das ist in Ordnung.
- Der Name der Datenbank muss auf `_test` enden. So kann die Testversion nicht versehentlich mit den echten Daten arbeiten.
- Läuft etwas schief, kannst du die Testversion stoppen oder entfernen. Das normale FoodStock läuft weiter.

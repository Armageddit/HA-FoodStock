# FoodStock Test

Die Testversion läuft neben dem normalen FoodStock. Sie hat einen eigenen Namen, einen eigenen Port (8003) und eine eigene Datenbank. Dein normaler Bestand bleibt unberührt.

## Einmalig einrichten

1. **Datenbank anlegen:** Öffne die Konfiguration des TimescaleDB-Add-ons und trage unter `databases` zusätzlich `foodstock_test` ein. Den Eintrag `foodstock` lässt du stehen. Starte TimescaleDB danach neu. Das normale FoodStock verbindet sich von selbst wieder.
2. **Besitzer setzen:** Öffne in pgAdmin die Datenbank `foodstock_test`, dann **Properties**, und wähle als **Owner** `foodstock_app`. Das darf nur der Benutzer `postgres`. Meldet pgAdmin „must be owner of database“, ist die Verbindung mit `foodstock_app` angemeldet: Trenne sie mit **Disconnect from server**, trage unter **Properties**, **Connection** als **Username** `postgres` ein und verbinde dich mit dessen Passwort neu.
3. **Testversion einstellen:** Öffne hier den Reiter **Konfiguration** und trage ein:
   - **Datenbank: Passwort** (`database_password`): dasselbe Passwort wie beim normalen FoodStock
   - **Geheimer Schlüssel** (`jwt_secret`): ein neuer, zufälliger Wert mit mindestens 32 Zeichen, nicht derselbe wie beim normalen FoodStock
   - **Administrator: Passwort** (`initial_admin_password`): ein Passwort mit mindestens 12 Zeichen für die Testversion
4. **Starten.** Melde dich mit `admin` und diesem Passwort an. Lösche danach das Passwort des Administrators wieder aus der Konfiguration und starte neu.

In der App trägst du als Server dieselbe Adresse wie sonst ein, aber mit `:8003` am Ende.

## Die Anmeldung klappt nicht

- Die Testversion kennt die Benutzer des normalen FoodStock nicht. Am Anfang gibt es nur `admin`.
- Es gilt das Passwort, das beim **ersten** Start in der Konfiguration stand. Ein später geändertes Passwort in der Konfiguration ändert das bestehende nicht.
- Passwort unbekannt: Trage in der Konfiguration bei **Administrator: Benutzername** einen neuen Namen ein und darunter ein neues Passwort mit mindestens 12 Zeichen. Speichere und starte neu. FoodStock legt diesen Benutzer als Administrator an, und du kannst dich damit anmelden.

## Gut zu wissen

- Am Anfang ist die Testversion leer. Produkte und Bestand des normalen FoodStock werden nicht übernommen.
- Die Sensoren der Testversion heißen `sensor.foodstock_test_…`, ihre Tagesmeldung beginnt mit „FoodStock Test“. Die Tagesmeldung lässt sich in der Konfiguration mit `notification_enabled` ausschalten.
- Auf dem Handy gibt es dazu die App „FoodStock Test“. Sie läuft neben der normalen App und hat eigene Einstellungen.
- Der Name der Datenbank muss auf `_test` enden. So kann die Testversion nicht versehentlich mit den echten Daten arbeiten.
- Läuft etwas schief, kannst du die Testversion stoppen oder entfernen. Das normale FoodStock läuft weiter.

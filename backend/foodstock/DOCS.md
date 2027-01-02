# FoodStock Test

Die Testversion läuft neben dem normalen FoodStock. Sie hat einen eigenen Namen, einen eigenen Port (8003) und eine eigene Datenbank. Dein normaler Bestand bleibt unberührt.

## Einmalig einrichten

1. **Datenbank anlegen:** Öffne die Konfiguration des TimescaleDB-Add-ons und trage unter `databases` zusätzlich `foodstock_test` ein. Den Eintrag `foodstock` lässt du stehen. Starte TimescaleDB danach neu. Das normale FoodStock verbindet sich von selbst wieder.
2. **Besitzer setzen:** Öffne in pgAdmin die Datenbank `foodstock_test`, dann **Properties**, und wähle als **Owner** `foodstock_app`. Das darf nur der Benutzer `postgres`. Meldet pgAdmin „must be owner of database“, ist die Verbindung mit `foodstock_app` angemeldet: Trenne sie mit **Disconnect from server**, trage unter **Properties**, **Connection** als **Username** `postgres` ein und verbinde dich mit dessen Passwort neu.
3. **Testversion einstellen:** Öffne hier den Reiter **Konfiguration** und trage ein:
   - **Datenbank: Passwort** (`database_password`): dasselbe Passwort wie beim normalen FoodStock
   - **Geheimer Schlüssel** (`jwt_secret`): ein neuer, zufälliger Wert mit mindestens 32 Zeichen, nicht derselbe wie beim normalen FoodStock
   - **Administrator: Passwort** (`initial_admin_password`): ein Passwort mit mindestens 12 Zeichen für die Testversion
4. **Starten.** Melde dich mit `admin` und diesem Passwort an.

In der App trägst du als Server dieselbe Adresse wie sonst ein, aber mit `:8003` am Ende.

## Die Anmeldung klappt nicht

Die Testversion kennt die Benutzer des normalen FoodStock nicht. Es gilt, was hier in der **Konfiguration** steht:

1. Trage bei **Administrator: Benutzername** und **Administrator: Passwort** ein, womit du dich anmelden willst. Das Passwort braucht mindestens 12 Zeichen. Mit dem Auge am Feld siehst du, was wirklich drinsteht.
2. Lass **Administrator: Passwort neu setzen** eingeschaltet, speichere und starte die Testversion neu.
3. Melde dich damit an, in der App mit `:8003` am Ende der Adresse.

Startet die Testversion danach nicht, steht der Grund im **Protokoll**. Oft ist das Passwort zu kurz.

## Gut zu wissen

- Am Anfang ist die Testversion leer. Produkte und Bestand des normalen FoodStock werden nicht übernommen.
- Die Sensoren der Testversion heißen `sensor.foodstock_test_…`, ihre Tagesmeldung beginnt mit „FoodStock Test“. Die Tagesmeldung lässt sich in der Konfiguration mit `notification_enabled` ausschalten.
- Auf dem Handy gibt es dazu die App „FoodStock Test“. Sie läuft neben der normalen App und hat eigene Einstellungen.
- Der Name der Datenbank muss auf `_test` enden. So kann die Testversion nicht versehentlich mit den echten Daten arbeiten.
- Läuft etwas schief, kannst du die Testversion stoppen oder entfernen. Das normale FoodStock läuft weiter.

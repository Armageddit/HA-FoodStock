# FoodStock Backend

Dieses Add-on stellt die private, authentifizierte REST-API für FoodStock bereit.
PostgreSQL bleibt ausschließlich innerhalb des Home-Assistant-Add-on-Netzwerks; die Android-App spricht nur diese API an.

## Einmalige Add-on-Konfiguration

Öffne **Einstellungen → Add-ons → FoodStock → Konfiguration** und ersetze vor dem Start mindestens diese Werte:

```yaml
database_host: 77b2833f-timescaledb
database_port: 5432
database_name: foodstock
database_user: foodstock_app
database_password: <PostgreSQL-Passwort>
jwt_secret: <zufälliger-geheimer-Wert-mit-mindestens-32-Zeichen>
initial_admin_username: admin
initial_admin_password: <neues-Admin-Passwort-mit-mindestens-12-Zeichen>
jwt_expires_hours: 168
```

In Benutzer und Passwort der Datenbank sind alle Sonderzeichen erlaubt. Einzige Ausnahme: Folgen auf ein `%` zwei Ziffern oder Buchstaben von A bis F, ist es als `%25` einzutragen, zum Beispiel `Tee%2542` für das Passwort `Tee%42`. Diese Schreibweise galt schon bisher, bestehende Einträge bleiben gültig.

Erzeuge den `jwt_secret` zum Beispiel auf dem Windows-Entwicklungsrechner mit `python -c "import secrets; print(secrets.token_urlsafe(48))"`. Der Start wird absichtlich abgebrochen, solange der Secret-Wert kürzer als 32 Zeichen ist. Nach dem ersten erfolgreichen Start ist der Bootstrap-Administrator in der Datenbank angelegt. Setze anschließend `initial_admin_password` wieder auf einen leeren Wert und starte das Add-on neu; dies verhindert, dass dieses Passwort weiter in der Add-on-Konfiguration liegt.

Passwort vergessen: Trage `initial_admin_username` und ein neues `initial_admin_password` ein, schalte `reset_admin_password` ein und starte neu. Der Benutzer bekommt dieses Passwort, ist wieder aktiv und Administrator. Schalte `reset_admin_password` danach aus, sonst gilt nach jedem Neustart wieder das Passwort aus der Konfiguration.

Version 1.0.2 verwendet für neue Passwörter den sicheren, in Python enthaltenen `scrypt`-Algorithmus. Dadurch besteht keine Abhängigkeit von `passlib`/`bcrypt`, die mit dem aktuellen Python-3.14-Image nicht kompatibel sind. Da der bisherige Add-on-Start beim ersten Administrator fehlgeschlagen ist, wurden dabei noch keine alten Benutzerpasswörter angelegt.

## Start und Überwachung

Ist PostgreSQL beim Start noch nicht bereit, etwa nach einem Neustart des ganzen Rechners, wartet das Add-on bis zu zwei Minuten. Lehnt die Datenbank die Anmeldung ab oder fehlt sie, bricht der Start sofort ab. Der Grund steht als letzte Zeile der Fehlermeldung im Protokoll.

Ist beim Add-on der Schalter **Watchdog** eingeschaltet, startet Home Assistant es neu, wenn es nicht mehr antwortet. Ein Ausfall der Datenbank allein löst keinen Neustart aus, FoodStock verbindet sich von selbst wieder.

## Anzeige in Home Assistant

Das Add-on legt vier Sensoren an, mit Wartungsaufgaben sechs, und hält sie aktuell: wenige Sekunden nach jeder Buchung und zusätzlich jede Minute. Nach einem Neustart von Home Assistant sind sie deshalb spätestens nach gut einer Minute wieder da.

| Sensor | Wert |
|---|---|
| `sensor.foodstock_abgelaufen` | Einträge, deren MHD vorbei ist |
| `sensor.foodstock_bald_ablaufend` | Einträge, deren MHD heute oder in den nächsten Tagen erreicht wird (`expiring_days`) |
| `sensor.foodstock_einkaufsliste` | Artikel, die noch zu kaufen sind |
| `sensor.foodstock_bestand` | Summe aller eingelagerten Mengen |
| `sensor.foodstock_wartung_faellig` | Wartungsaufgaben, deren Termin heute oder vorbei ist |
| `sensor.foodstock_wartung_bald` | Wartungsaufgaben, deren Termin in den nächsten Tagen kommt (`expiring_days`) |

Die beiden Sensoren für die Wartung erscheinen erst, wenn in der App die erste Aufgabe angelegt ist.

Die Option `language` ändert nur die angezeigten Namen der Sensoren und ihre Einheit (`unit_of_measurement`, zum Beispiel „items“ statt „Artikel“). Die Kennungen in der Tabelle und alle anderen Attribute sind in jeder Sprache gleich.

Für eine zweite Installation daneben setzt die Umgebungsvariable `FOODSTOCK_NAME` einen anderen Namen. Mit `FoodStock Test` heißen die Sensoren `sensor.foodstock_test_…`.

Die Produkte stehen im Attribut `produkte`, höchstens 50 je Sensor, mit `name`, `menge` und `einheit`, bei den ersten beiden auch mit `mhd` und `tage` (Tage bis zum MHD). Bei der Wartung heißt das Attribut `aufgaben` und enthält `name`, `termin` und `tage`. `weitere` nennt die Anzahl der nicht aufgeführten.

Einmal am Tag kommt eine Meldung, wenn etwas abgelaufen ist, bald abläuft oder eine Wartung ansteht. Läuft das Add-on zur eingestellten Zeit nicht, kommt sie nach dem Start, aber nie zweimal am selben Tag. Das gilt auch, wenn die Uhrzeit oder der Dienst geändert wird.

| Option | Vorgabe | Bedeutung |
|---|---|---|
| `expiring_days` | `7` | So viele Tage vorher gilt ein Artikel als bald ablaufend und eine Wartung als bald fällig |
| `notification_enabled` | `true` | Tagesmeldung ein oder aus |
| `notification_time` | `"08:00"` | Uhrzeit in der Zeitzone von Home Assistant |
| `notification_service` | leer | Leer: Benachrichtigung in Home Assistant. Fürs Handy der Dienst der Home-Assistant-App, zum Beispiel `notify.mobile_app_handy` |
| `language` | `de` | Sprache der Sensornamen, der Tagesmeldung und des Protokolls: `de`, `en`, `es`, `fr`, `it`, `ja`, `ko` oder `nl` |

Nach einer Änderung das Add-on neu starten. Bestehende Installationen übernehmen die Vorgaben von selbst.

Beispiel für ein Dashboard: **Karte hinzufügen → Manuell** und einfügen:

```yaml
type: markdown
title: FoodStock
content: |-
  **{{ states('sensor.foodstock_abgelaufen') }} abgelaufen, {{ states('sensor.foodstock_bald_ablaufend') }} bald ablaufend**
  {% for p in (state_attr('sensor.foodstock_abgelaufen', 'produkte') or []) + (state_attr('sensor.foodstock_bald_ablaufend', 'produkte') or []) -%}
  - {{ p.name }}, {{ p.menge }} {{ p.einheit }}, MHD {{ p.mhd }}
  {% endfor %}
  **{{ states('sensor.foodstock_einkaufsliste') }} einkaufen**
  {% for p in state_attr('sensor.foodstock_einkaufsliste', 'produkte') or [] -%}
  - {{ p.name }}, {{ p.menge }} {{ p.einheit }}
  {% endfor %}
```

Die Sensoren haben keine eindeutige ID und lassen sich deshalb nicht in der Oberfläche umbenennen. Wird das Add-on gestoppt, bleiben die letzten Werte bis zum Neustart von Home Assistant stehen.

### Noch zu prüfen

Getestet ist die Anbindung nur mit einem nachgebauten Home Assistant. So lässt sie sich nach dem Update prüfen:

1. Im Protokoll des Add-ons steht `Home Assistant: verbunden, Sensoren sind aktuell` und die Uhrzeit hinter `jetzt ist es` stimmt.
2. In den Entwicklerwerkzeugen unter **Zustände** nach `foodstock` suchen: Es erscheinen vier Sensoren, mit Wartungsaufgaben sechs. Die Zahlen passen zur App.
3. Einen Artikel einlagern: Der Bestand steigt nach wenigen Sekunden.
4. Home Assistant neu starten: Nach gut einer Minute sind die Sensoren wieder da.
5. Ist etwas abgelaufen oder läuft bald ab, kommt die erste Meldung gleich nach dem Update, vor 8 Uhr erst um 8 Uhr. Nach einem Neustart des Add-ons kommt am selben Tag keine zweite, am nächsten Tag zur eingestellten Uhrzeit wieder eine.
6. Den Dienst fürs Handy in den Entwicklerwerkzeugen unter **Aktionen** mit einem kurzen Text ausprobieren und erst dann in `notification_service` eintragen.

## Sprachen

Deutsch, Englisch, Spanisch, Französisch, Italienisch, Japanisch, Koreanisch und Niederländisch. **Die Übersetzungen hat noch kein Muttersprachler geprüft.**

* In der Weboberfläche wählt jeder seine Sprache oben neben der Darstellung, auch schon auf der Anmeldeseite. Ohne Auswahl gilt die Sprache des Browsers, und gibt es die nicht, Deutsch.
* Die API antwortet in der Sprache aus dem Header `Accept-Language`, ohne ihn auf Deutsch.
* Für alles, was ohne Anfrage entsteht, gilt die Option `language` in der Add-on-Konfiguration.

Die Texte liegen in `app/languages` und `translations`. Wie eine weitere Sprache dazukommt, steht in `docs/07-localization.md`.

## Persistenter Speicher

Das Add-on nutzt ausschließlich das von Home Assistant vorgesehene, persistente `/data`-Verzeichnis. Die integrierte Verwaltungsoberfläche ist nach dem Start direkt im Home-Assistant-Menü **FoodStock** (Ingress) und im Heimnetz unter `http://<Home-Assistant-IP>:8000/ui/` erreichbar:

```
/data/foodstock/products/
/data/foodstock/expiration-images/
/data/foodstock/backups/
/data/foodstock/exports/
```

Produktbilder werden mit `POST /products/{id}/image` als JPEG, PNG oder WebP hochgeladen. MHD-Fotos werden in Version 1.0 bewusst noch nicht hochgeladen: die OCR bleibt auf dem Smartphone und ein Foto wird standardmäßig verworfen.

## API und App-Vertrag

Jeder Fehler hat neben dem Text `detail` ein festes Kürzel `code`, zum Beispiel `barcode_taken`. Alle Kürzel stehen in `docs/05-api.md`.

Nach `POST /auth/token` (Formfelder `username`, `password`) muss jede App-Anfrage den Header `Authorization: Bearer <access_token>` tragen. Die interaktive vollständige OpenAPI-Dokumentation steht unter `/docs` bereit.

Wichtige Endpunkte: `GET/POST/PATCH /products`, `DELETE /products/{id}` (Deaktivierung), `GET /scan/{barcode}`, `POST/PATCH/DELETE /products/{id}/barcodes` (weitere Barcodes), `POST /products/{id}/merge` (zwei Produkte zusammenführen), `POST /inventory`, `POST /products/{id}/consume`, `POST /products/{id}/correct`, `GET/PATCH /shopping-list`, `GET /expiring`, `GET/POST/PATCH /storage-locations`, `GET/POST/PATCH /users`, `GET /transactions` (Admin) und `GET/POST/PATCH/DELETE /maintenance`.

Für offline gespeicherte schreibende Vorgänge sendet die App eine eigene UUID als `client_operation_id`. Derselbe Vorgang kann damit sicher wiederholt werden, ohne den Bestand zweimal zu verändern. Verbrauch und Korrekturen sind serverseitige Transaktionen; der Server wählt beim Verbrauch die aktive Einheit mit dem frühesten MHD und erzeugt bei Bedarf eine `missing`-Einheit, wodurch negative Bestände korrekt dargestellt werden. Bei Korrekturen nach unten nennt der Administrator die Packungen, die es nicht mehr gibt; der Server wählt nie selbst aus. Ist der Bestand beim Einlagern im Minus, entscheidet der Nutzer: Entweder waren die fehlenden Stücke aus der neuen Packung (`settle_missing`), dann zählt sie entsprechend weniger, oder die Packung zählt voll und die Fehlmenge wird ausgebucht. Beides steht im Verlauf als Korrektur.

## Sicherheitsbetrieb

* PostgreSQL-Port nicht veröffentlichen; die Datenbank ist nur für FoodStock im Add-on-Netzwerk bestimmt.
* Den API-Port nur im Heimnetz und extern ausschließlich über das WireGuard-VPN der FRITZ!Box verwenden. Für den Produktivbetrieb vor der Android-Verteilung HTTPS über einen geeigneten Home-Assistant-Ingress/Reverse-Proxy aktivieren.
* Für die Sensoren hat das Add-on mit `homeassistant_api` Zugriff auf Home Assistant, laut Home Assistant mit den Rechten eines Administrators. FoodStock setzt damit nur die vier Sensoren und verschickt die Tagesmeldung. Der Zugangsschlüssel kommt vom Supervisor, wird nicht gespeichert und nicht protokolliert.
* Sichere Passwörter, regelmäßig aktualisierte Add-ons und mindestens ein externes Backup der PostgreSQL-Datenbank **und** von `/data/foodstock` verwenden. Eine Wiederherstellung regelmäßig testen.

## Tests

```bash
cd backend/foodstock
python -m unittest discover tests
```

Tests mit gleichzeitigen Buchungen brauchen PostgreSQL und werden sonst übersprungen. Mit einer leeren Datenbank, die danach gelöscht werden kann, laufen alle Tests darauf:

```bash
FOODSTOCK_TEST_POSTGRES=postgresql+psycopg://benutzer:passwort@rechner/leere_datenbank python -m unittest discover tests
```

Die Tests nutzen eine temporäre SQLite-Datenbank und fragen weder Open Food Facts noch Home Assistant wirklich ab.

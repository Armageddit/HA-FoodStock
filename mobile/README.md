# FoodStock Mobile

Android-App (Flutter) für FoodStock. Sie spricht die REST-API des Backends an, und nur wenn es nicht
erreichbar ist, für neue Produkte auch Open Food Facts.

```bash
cd mobile
flutter pub get
flutter analyze
flutter test
flutter build apk --release --split-per-abi
```

Die Testversion läuft auf dem Handy neben der normalen App, mit eigenem Namen und Symbol. Ihre
Bilder liegen in `android/app/src/testversion`.

```bash
flutter build apk --release --split-per-abi -P appIdSuffix=.test \
  --dart-define="FOODSTOCK_NAME=FoodStock Test" --dart-define=FOODSTOCK_URL=http://<adresse>:8003
```

Die Versionsnummer steht an zwei Stellen und muss an beiden gleich sein:
`pubspec.yaml` und `lib/core/app_version.dart`.

Die Backend-Adresse wird in der App eingestellt und gespeichert. Der Vorgabewert steht in
`lib/services/api_config.dart`.

## Aufbau

| Ordner | Inhalt |
| --- | --- |
| `lib/scan/` | Kamera, Barcode- und MHD-Erkennung, ohne Oberfläche |
| `lib/services/` | Zugriffe auf das Backend |
| `lib/models/` | Datenformate des Backends (`*.g.dart` erzeugt `dart run build_runner build`) |
| `lib/ui/` | Seiten, gemeinsame Bausteine in `lib/ui/widgets/` |
| `lib/l10n/` | Texte, eine Datei je Sprache. `generated/` erzeugt Flutter beim Bauen daraus |

### Sprachen

Alle sichtbaren Texte stehen in `lib/l10n/app_<Kürzel>.arb`, auch die aus Diensten und die für TalkBack. Im Code heißen
sie `l10n.<name>`, ohne `BuildContext`, damit auch Dienste ohne Oberfläche sie benutzen können (`AppLanguage`).

- Nach einer Änderung an den Textdateien: `flutter gen-l10n`. Bauen und Testen erledigen das sonst selbst.
- Eine neue Sprache braucht nur ihre Textdatei, mit `languageName` und `languageFlag`. Die Wortliste steht ab Server
  1.0.8 in `docs/07-localization.md`, App und Weboberfläche benutzen dieselben Wörter.
- Fehlt ein Text, gilt der englische. `test/texts_test.dart` meldet fehlende Texte, falsche Platzhalter und deutsche
  Texte im Code, `test/languages_on_screen_test.dart` abgeschnittene Texte auf jeder Seite.
- In der Einzahl steht die Zahl immer als Platzhalter (`one{{n} jour}`), denn im Französischen gilt sie auch für 0.
- Der Name des Produkts kommt als `{app}` aus `ApiConfig.productName`. Den Namen unter dem Symbol auf dem Handy setzt
  `android/app/build.gradle.kts`.
- Nach dem Umschalten baut sich alles neu auf (`_languageChanged` in `main.dart`). Wer einen Text aufhebt, hebt
  besser auf, wie er gebildet wird, so wie `SessionCheck.message`. Fertig gespeicherte Texte wechseln nicht mit.
- Deutsch bleibt, was der Server oder das Handy so speichert: die Einheit `Stück` (`defaultUnit`), feste Gründe im
  Verlauf und die Auswahl bei den Rezeptvorschlägen. Übersetzt wird erst bei der Anzeige.
- Jede Anfrage an den Server nennt die Sprache (`Accept-Language`). Fehler unterscheidet die App am Statuscode oder
  am `code` der Antwort, nie am Text. Server vor 1.0.8 schicken keinen `code` und antworten deutsch.
- Die Erkennung des MHD in `lib/scan/` hängt nicht von der Sprache der App ab.
- Ein Datum wird immer mit `formatDate` angezeigt. Ausgewählt wird es auf Englisch nur im Kalender
  (`dateEntryMode`), denn getippt wäre `01/02/2027` nicht eindeutig.

### Regeln für die Kamera

- Es gibt nur ein Kamera-Paket (`camera`) und nur einen Besitzer: `ScanCamera`. Zwei Pakete
  gleichzeitig (früher `mobile_scanner` und `camera`) haben sich gegenseitig blockiert.
- Seiten rufen nur `start()` und `stop()` auf. `ScanCamera` öffnet und schließt nacheinander,
  bemerkt ausbleibende Bilder und startet die Kamera dann selbst neu.
- `takePicture()` wird nicht benutzt, weil die Aufnahme auf Samsung-Geräten hängen blieb.
  Ein „Foto“ ist das aktuelle Bild aus dem laufenden Bildstrom.
- Barcodes werden bei 1× fast im ganzen Bild gesucht, das MHD bei 2× in einem schmalen Rahmen.
- Ein einzelner Barcode gilt sofort. Sind mehrere im Bild, markiert die Kamera alle (`BarcodeMarks`): Man tippt
  einen an oder hält ihn eine Sekunde in der Mitte. Liegt zwei Sekunden lang keiner dort oder wechselt es drei
  Sekunden lang hin und her, kommt die Liste mit den Namen. Das entscheidet `BarcodeVote`, geraten wird nie.
- Kleine Barcodes fehlen immer wieder in einzelnen Bildern. Sie zählen deshalb eine halbe Sekunde weiter mit, sonst
  flackern die Markierungen und der andere Barcode gilt plötzlich als einziger.
- Am Bildrand gilt für das MHD ein Schutzrahmen (`joinWords`): Ein Datum ohne oder mit einstelligem
  Tag zählt nur, wenn daneben Platz für die fehlenden Ziffern wäre. „Daneben“ richtet sich nach der
  Schrift, auch auf einer gedrehten Packung. Schräge Zeilen zählen nicht.
- Bei mehreren Daten zählt „MHD“ oder „haltbar“ mehr als ein bloßes „bis“. Bleibt offen, welches das
  Herstelldatum ist, wird nichts erkannt. Echte Aufdrucke dazu stehen in
  `test/scan/date_prints_test.dart`, neue Fehlerfälle gehören dorthin.
- Ein Datum von heute oder früher könnte das Herstelldatum sein, dessen MHD noch nicht im Bild ist
  (`MaybeMade`). Steht „MHD“ nicht direkt davor, zählt es erst, wenn das Bild ruhig steht (`StillWatch`).
- Aufdrucke aus einzelnen Punkten liest ML Kit nur weichgezeichnet und in der Form verändert
  (`dotFilters`). Je Kamerabild kommt ein Filter dran, immer reihum. Den passenden gleich zu wiederholen
  war kaum schneller und ergab beim Schwenken mehr falsche Daten. Gleichzeitig auswerten bringt nichts:
  ML Kit arbeitet die Bilder doch nacheinander ab.
- Lesen Bilder oder Filter verschiedene Daten, zählt eines nur, wenn es mehr als doppelt so viel Gewicht hat wie
  jedes andere (`DateVote`). Sonst wird nichts erkannt, denn welcher Filter recht hat, ist nicht zu sehen. Ist das
  richtige Datum viel seltener zu lesen als ein falsches, hilft auch das nicht.
- Stehen Spalten nebeneinander, mischt ML Kit die Zeilen. `joinWords` rückt eine Beschriftung direkt vor das
  Datum darunter, aber nur, wenn es eindeutig dazugehört. Im Zweifel bleibt die Reihenfolge von ML Kit.
  Ergibt die schon ein anderes Datum, gilt das geordnete nur, wenn jedes Datum unter seiner eigenen
  Beschriftung steht und aus einem möglichen Herstelldatum ein klares MHD wird, sonst keins von beiden.
- Ausgewertet wird genau der sichtbare Rahmen. Ein erkanntes MHD wird nie ohne Bestätigung gebucht.

### Buchen ohne Verbindung

Alle Buchungen gehen über die Warteschlange `Outbox` (`lib/services/outbox.dart`), nie direkt über
`InventoryService`.

- Eine Buchung wird erst auf dem Handy gespeichert, dann gesendet und nach der Bestätigung des
  Servers entfernt. Ihre `client_operation_id` bleibt gleich, deshalb bucht der Server sie nur
  einmal, auch wenn die Antwort verloren geht oder die App beendet wird.
- Gesendet wird der Reihe nach und nie zweimal gleichzeitig: beim Start, bei der Rückkehr in die
  App, nach jeder erfolgreichen Anfrage, mit „Jetzt senden“ und jede Minute, solange etwas wartet
  und die App zu sehen ist.

| Antwort | Was passiert |
| --- | --- |
| keine, fremde Seite | bleibt in der Warteschlange, später alles erneut |
| 401 | wie oben, weiter nach der Anmeldung |
| 5xx | später erneut, andere Artikel gehen weiter |
| andere 4xx | bleibt mit Grund stehen, bis der Nutzer sie erneut sendet oder verwirft |

- Bei 4xx und 5xx warten nur spätere Buchungen desselben Artikels. Bekommt der Nutzer den Fehler
  sofort zu sehen und hat seine Eingaben noch, wird die Buchung nicht aufbewahrt. Das gilt nur für 4xx.
  Bei 5xx kann der Server trotzdem gebucht haben, deshalb wartet sie und behält ihre Kennung.
- `Outbox.changed` meldet alles, was den angezeigten Bestand ändert, auch Ablehnen und Verwerfen.
- „Geöffnet“ ist eine einzige Buchung mit zwei Schritten. Scheitert der zweite, bleibt sie stehen.
- Ein unbekanntes Produkt wird beim Senden angelegt. Gibt es den Barcode schon (409), gilt das
  vorhandene. Ist es entfernt, geht Einlagern erst nach dem Zurückholen, Auslagern immer.
- Ist das gebuchte Produkt inzwischen in einem anderen aufgegangen (404), sucht `Outbox` es über den
  Barcode und bucht dort. Die Kennung bleibt gleich. Deshalb gehört zu jeder Buchung ein Barcode, auch wenn
  niemand gescannt hat.
- Jede Buchung gehört zu ihrer Serveradresse und geht nie an eine andere.
- Der Server bucht unter dem Namen, der beim Senden angemeldet ist. Hat jemand anderes gebucht,
  fragt die App deshalb vor der Anmeldung nach.
- „Korrigieren“ und „Produkt entfernen“ senden zuerst, was für das Produkt wartet, und bleiben
  gesperrt, solange das nicht gelingt. Sonst würde es nach der Korrektur ein zweites Mal zählen.
- `OfflineCache` merkt sich Produkte, Lagerorte, Bestand und Einkaufsliste des eingestellten Servers.
  Angezeigt wird dieser Stand immer mit Uhrzeit, wartende Buchungen sind eingerechnet (`stockAfter`), auch
  in der Ablaufliste und auf „Start“. Was nur der Server weiß, fehlt dort ohne Verbindung.
- Beides liegt in `shared_preferences`. `SharedPreferences.getInstance` muss bleiben: Dort kehrt
  `setString` unter Android erst nach dem Schreiben der Datei zurück, bei `SharedPreferencesAsync`
  nicht.

### Einkaufsliste abhaken

Ein Haken geht über dieselbe Warteschlange (`Outbox.mark`), deshalb stimmt die Reihenfolge mit den
Buchungen desselben Artikels. Er ist ein `PendingBooking` mit `listStatus` und ändert keinen Bestand.

- Je Produkt wartet nur der letzte Stand. Ein neuer Haken ersetzt den alten und stellt sich hinten an.
- Ein alter Haken soll nicht nach dem Einlagern desselben Produkts ankommen, sonst gälte er für den nächsten
  Einkauf. Für dieses Handy ist das sicher: Hängt er fest, wartet das Einlagern dahinter, auch wenn erst der
  Server den Barcode zuordnet.
- Hat ein anderes Handy inzwischen eingelagert, sieht die App das vor dem Senden an `added_at` der
  Packungen (ab 1.0.5) und lässt den Haken weg. Weil die Uhren nicht gleich gehen müssen, zählt das erst
  zwei Minuten nach dem Abhaken. Was das Handy selbst davor eingelagert hat, ist ausgenommen (`storedAt`).
  Nicht zu erkennen ist es, wenn das dort Eingelagerte schon wieder verbraucht ist: Dann gilt der alte Haken.
- 404 heißt, es steht nicht mehr auf der Liste: still weglassen. Die App fragt dafür die Liste noch
  einmal ab, denn 404 antwortet auch ein fremder Server.
- Haken haben keine Kennung, denn zweimal abhaken ändert nichts. Sie gehören auch keinem Benutzer.

### Neue Produkte ohne den Server

`PublicProducts` fragt Open Food Facts nur beim Einlagern und nur, wenn der Server nicht antwortet und das
Handy den Barcode nicht kennt. War der Server zuletzt weg, bekommt er vorher zwei Sekunden Zeit. Antwortet er
später doch noch, gilt seine Antwort.

- Die Anfrage enthält nur den Barcode und als Kennung Name und Version der App. Sie geht nie über
  `FoodStockApiClient.send`, dort kämen Anmeldung und Sprache dazu.
- Nur https, nur `world.openfoodfacts.org`, keine Weiterleitung, 8 Sekunden, höchstens 256 KB, nur Barcodes
  mit richtiger Prüfziffer. Alles, was nicht wie eine Antwort von dort aussieht, zählt als nicht erreichbar.
- Dort kann jeder etwas eintragen. `publicText` kürzt deshalb auf 255 Zeichen und entfernt Steuerzeichen, auch bei
  Vorschlägen, die über den Server kommen.
- `piecesIn` liest die Packungsgröße mit denselben Regeln wie `pieces` im Backend. Die Beispiele in den
  Tests sind auf beiden Seiten dieselben.
- In Tests antwortet immer eine Attrappe.

### Wechsel der Serveradresse

Anmeldung, Rolle, wartende Buchungen, `OfflineCache`, `ServerVersion` und Produktbilder gelten nur für
die Adresse, von der sie stammen. Den Token bekommt nur der Server, der ihn ausgestellt hat, auch
wenn eine Anfrage wiederholt wird.

Die Adresse kann sich ändern, während eine Anfrage läuft. Wer nach einer Antwort weitermacht, prüft
deshalb vorher, ob sie noch gilt (`Outbox._sameServer`, `ServerVersion.require`,
`AuthService.loadUser`).

Bevor ein Passwort ohne https ins Internet ginge, fragt die App nach. Was ein Passwort verschickt, ruft
deshalb vorher `acceptsConnection` auf.

### Was der Server können muss

Packungswahl, Produktbilder und Verringern beim Korrigieren brauchen FoodStock 1.0.4 auf dem Server
(`ServerVersion`).

- Ein älterer Server übersieht die gewählte Packung stillschweigend und bucht eine andere. Die App
  bietet die Wahl dort nicht an. Vor dem Senden fragt `Outbox` noch einmal nach der Version, denn
  zwischen Buchen und Senden kann der Server ein anderer sein. Ist er zu alt, bleibt die Buchung als
  abgelehnt stehen.
- Packungen, die selbst noch auf den Server warten, haben dort noch keine Nummer und sind deshalb
  nicht wählbar.
- Beim Verringern sagt der Nutzer, welche Packungen fehlen. Vorgeschlagen ist das früheste MHD. Die App
  nennt dem Server immer die Packungen, auch wenn es nichts zu wählen gab. So fällt auf, wenn
  inzwischen jemand anders etwas entnommen hat.
- Ist der Bestand im Minus, fragt die App vor dem Einlagern, ob das Entnommene aus dieser Packung war
  (`PendingBooking.alreadyTaken`, am Server `settle_missing`). Auch diese Antwort übersieht ein älterer
  Server, deshalb gilt derselbe Schutz wie bei der Packungswahl. Das Minus steht nur beim Produkt,
  nicht in den Packungen, `OfflineCache` merkt es sich nach jeder Buchung.
- Ein älterer Server ließ beim Verringern alle Packungen stehen. Zeigt „Bestand“ deshalb mehr, als da
  ist (`surplus`), lässt es sich ab 1.0.4 mit „Korrigieren“ richtigstellen, auch ohne die Menge zu
  ändern. „Welche fehlen?“ richtet sich deshalb nach den Packungen in der Liste, nicht nach der
  Differenz zum Gesamtbestand.
- Ab 1.0.4 beendet ein neues Passwort alle Anmeldungen. Die App kündigt das an.
- „Stück pro Packung“ merkt sich der Server ab 1.0.5 bei einem neuen Produkt, ab 1.0.6 auch beim Einlagern
  eines bekannten (`PendingBooking.packageSize`). Vorher fehlt „Ändern“ auf der Scan-Seite. Wie sich die Menge
  dabei ändert, steht in `quantityForSize`. Wurde ein Produkt ohne Verbindung für neu gehalten und hat auf dem
  Server schon eine Packungsgröße, gilt die vorhandene.
- Bei einem neuen Produkt fragt das Formular nach der Packungsgröße (`PackageQuestion`), vorher geht „Einlagern“
  nicht. Die Zahl von Open Food Facts ist nur hervorgehoben. Gefragt wird auch, wenn der Server nicht antwortet und
  das Handy den Barcode nicht kennt: Dann ist das Produkt fast immer neu. Kennt der Server es doch, ändert die
  Antwort 1 daran nichts.
- Wartungsaufgaben brauchen 1.0.6, mehrere Barcodes pro Produkt 1.0.7, siehe unten.

### Mehrere Barcodes pro Produkt

Einzelflasche und Sechserpack sind ein Produkt mit zwei Barcodes, gezählt wird immer in Stück. Ein Server
vor 1.0.7 nennt keine weiteren Barcodes (`extraBarcodes` ist dann null), und die App zeigt alles wie vorher.

- Jeder Barcode hat seine eigene Packungsgröße. Immer `sizeOf(barcode)` fragen, denn `packageSize` ist nur
  die vom Hauptbarcode.
- Was zu einem Produkt wartet, kann über jeden seiner Barcodes gebucht sein (`PendingBooking.isFor`).
- Die beim Einlagern gewählte Packungsgröße geht mit dem gescannten Barcode an den Server und gilt nur für ihn.
- Kennt der Server einen gescannten Barcode nicht, lässt er sich einem vorhandenen Produkt zuordnen
  (`LinkBarcodePage`). Das darf jeder, braucht aber eine Verbindung. Nach der Packungsgröße fragt die App dabei
  mit derselben `PackageQuestion` wie bei einem neuen Produkt, aber nur, wenn sie dort noch nicht beantwortet ist.
- Auf der Produktseite stehen alle Barcodes eingeklappt (`ProductBarcodes`). Der Hauptbarcode gehört zum
  Formular, Änderungen an den weiteren gelten sofort.
- Zusammenführen (`mergeProducts`) löscht das andere Produkt auf dem Server und lässt sich nicht zurücknehmen.
  Vorher muss gesendet oder verworfen sein, was auf diesem Handy dafür wartet. Nach einer verlorenen Antwort
  sieht die App nach, ob es schon geschehen ist. Ein zweiter Versuch fände das andere Produkt nicht mehr. Als
  Beleg gelten nur dessen Barcodes: Es kann auch in einem dritten aufgegangen sein.
- Steht das andere mit 1 Stück pro Packung da, lässt sich in der Rückfrage die richtige Größe nennen. Sie wird
  danach in einer eigenen Anfrage gesetzt.
- Gehört ein Barcode laut Server jetzt zu einem anderen Produkt als auf dem Handy gemerkt, nimmt
  `OfflineCache.remember` das alte heraus und lädt Produkte und Bestand neu.

### Wartungsaufgaben

Wer sie nicht in den Optionen einschaltet (`MaintenanceSetting`, je Handy, anfangs aus), sieht nichts
davon. Ein Server vor 1.0.6 nennt in `/dashboard` keine, dann fehlt auch das Feld auf „Start“.

- Erledigen geht nicht über `Outbox`, sondern nur mit Verbindung. Kommt keine Antwort, behält
  `MaintenanceService` die Vorgangsnummer, bis sich die Aufgabe ändert. Ein zweiter Versuch zählt
  deshalb nicht doppelt.
- Beim Anlegen gibt es keine Vorgangsnummer. Nach einer verlorenen Antwort sieht das Formular in der
  Liste nach, bevor es noch einmal anlegt.
- Beim Bearbeiten geht nur an den Server, was sich geändert hat. Ein neuer Name darf den Termin nicht
  zurückdrehen, wenn jemand die Aufgabe gerade erledigt hat.
- Den nächsten Termin rechnet der Server aus. `MaintenanceInterval.after` rechnet genauso und ist nur
  für den Vorschlag im Formular da. Ein von Hand gewählter Termin bleibt stehen.
- `MaintenanceService.changed` meldet jede Änderung, auch wenn „Rückgängig“ erst nach dem Verlassen
  der Seite getippt wird.

### Produktbilder

- `ProductImages` hält sie als Dateien auf dem Handy, höchstens 50 MB, je Serveradresse in einem
  eigenen Ordner. Neu gefragt wird erst, wenn sich `updated_at` des Produkts ändert, und mit ETag.
- `ProductImage` lädt nur, was zu sehen ist, und dekodiert auf die gezeigte Größe. Bilder nie mit
  `Image.network` oder in voller Größe anzeigen.
- `ImagePreload` lädt nach dem Auffrischen fehlende und veraltete Bilder vorab, eins nach dem anderen und nur,
  wenn gerade kein sichtbares lädt. Vor jedem Bild fragt die App Android, ob das Netz ein Datenlimit hat
  (`Network`, `MainActivity.kt`). Dann und im Zweifel lädt sie nur, was zu sehen ist. Ein VPN kann sein Netz auch zu Hause als
  begrenzt melden, das hängt von der VPN-App ab.
- Vorab füllt sie den Platz nur zu vier Fünfteln, sonst verdrängte ein Bild das nächste im Kreis. Zuerst kommt,
  was Bestand hat oder auf der Einkaufsliste steht, und nur dafür verschwinden andere.
- Das Bild von Open Food Facts ist vor der Wahl zu sehen, beim Anlegen und auf der Produktseite (`PublicPicture`).
  Diese Vorschau lädt das Handy selbst (`PublicImages`): ohne die Anmeldung des eigenen Servers, nur über https
  und nur von openfoodfacts.org, auch nach einer Weiterleitung. Klappt sie nicht, bleibt die Wahl möglich.
- Das Produktfoto macht die Kamera-App des Handys (`image_picker`), sie verkleinert es auch gleich.
  Die Kamera der App bleibt dabei aus.
- Ein neues Produkt bekommt sein Bild beim Einlagern (nur Administratoren, ab Server 1.0.4): ein eigenes
  Foto, oder der Server holt es bei Open Food Facts. `ImageQueue` setzt es erst nach der bestätigten Buchung,
  im Hintergrund. Die Buchung kann daran nicht scheitern, und ein vorhandenes Bild wird nicht ersetzt. Fotos, die
  noch warten, liegen im Ordner `fotos` der App. Was dort zu nichts mehr gehört, löscht sie beim Start.
- Nach einem Start ohne Verbindung zählt für diese Auswahl die zuletzt bekannte Rolle
  (`AuthService.isProbablyAdmin`), für alles andere weiter nur `isAdmin`.

## Test gegen ein echtes Backend

`test/backend_contract_test.dart` prüft alle Aufrufe der App gegen ein lokal gestartetes Backend
mit leerer Testdatenbank, `test/outbox_contract_test.dart` die Warteschlange mit verlorenen
Antworten. Ohne die Variablen werden sie übersprungen. Sie schreiben Testdaten und lehnen deshalb
alles außer `localhost` ab. Beide laufen auch gegen ältere Server, was der nicht kann, wird ausgelassen.

```bash
FOODSTOCK_TEST_URL=http://127.0.0.1:8055 FOODSTOCK_TEST_USER=... FOODSTOCK_TEST_PASSWORD=... \
  flutter test test/backend_contract_test.dart test/outbox_contract_test.dart
```

## Gerätetest

`integration_test/device_test.dart` prüft auf einem angeschlossenen Handy die echte Kamera, die
Erkennung mit künstlich erzeugten Bildern und den ganzen Ablauf gegen das lokale Test-Backend. Für
die Buchungen ohne Verbindung steht ein kleiner Zwischenserver im Test, der die Verbindung kappt oder
Antworten verschluckt. Tests für neuere Server überspringen sich bei einem älteren.
Mit `-P appIdSuffix=.geraetetest` entsteht dafür eine eigene App. Die normale App, die Testversion
und ihre Anmeldungen bleiben unberührt. Nicht `flutter test integration_test` ohne diesen Zusatz benutzen: Das
deinstalliert am Ende die normale App.

```bash
flutter build apk --release --target-platform android-arm64 -t integration_test/device_test.dart \
  -P appIdSuffix=.geraetetest --dart-define=FOODSTOCK_TEST_URL=http://127.0.0.1:8055 \
  --dart-define=FOODSTOCK_TEST_USER=... --dart-define=FOODSTOCK_TEST_PASSWORD=...
adb reverse tcp:8055 tcp:8055
adb install -r build/app/outputs/flutter-apk/app-release.apk
adb shell pm grant com.foodstock.foodstockmobile.geraetetest android.permission.CAMERA
adb shell am start -n com.foodstock.foodstockmobile.geraetetest/com.foodstock.foodstockmobile.MainActivity
adb logcat -s flutter
```

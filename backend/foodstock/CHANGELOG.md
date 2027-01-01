# Changelog

## 1.0.5-test1

- Erste Testversion. Der Inhalt ist derselbe wie bei 1.0.5. Die Einrichtung steht im Reiter „Dokumentation“.

## 1.0.5

### Neu

- **Rückgängig:** Eine versehentliche Auslagerung lässt sich im Änderungsverlauf der App zurücknehmen. Die Packungen kommen mit MHD und Lagerort wie vorher zurück. Nur für Administratoren, ab App 0.3.3.
- **Stück pro Packung:** Beim Produkt lässt sich eintragen, wie viel in einer Packung ist, zum Beispiel 10 bei Eiern. Beim Einlagern steht diese Menge schon da.
- **Tag des Einlagerns:** Die App kann den Bestand danach filtern und sortieren, ab App 0.3.3.
- **Logo** für Home Assistant und die Weboberfläche.

### Gut zu wissen

- Beim ersten Start wird die Datenbank um das Feld „Stück pro Packung“ ergänzt. Produkte, Bestand und Verlauf bleiben unverändert.

## 1.0.4

### Neu

- **Sensoren in Home Assistant** für abgelaufene und bald ablaufende Lebensmittel, Einkaufsliste und Bestand.
- **Tägliche Meldung**, wenn etwas abläuft. Uhrzeit, Vorlauf und Empfänger sind einstellbar.
- **Packung wählen:** Beim Auslagern lässt sich angeben, welche Packung es war.
- **Bestand korrigieren:** Fehlt etwas, wird gefragt, welche Packungen es waren. Vorgeschlagen werden die mit dem frühesten MHD.
- **Einlagern bei Bestand im Minus:** Es wird gefragt, ob die vorher entnommenen Stücke aus der neuen Packung waren.
- **Produktbilder** hochladen oder von Open Food Facts holen.
- **Weboberfläche:** dunkler Modus und Datum als TT.MM.JJJJ.

### Behoben

- Nach einem Teilkauf steht der Rest wieder auf der Einkaufsliste.
- Gleichzeitige oder wiederholte Buchungen verfälschen die Einkaufsliste nicht mehr.
- Ist die Datenbank beim Start noch nicht bereit, wartet FoodStock bis zu zwei Minuten.
- Ungültige Eingaben ergeben verständliche Meldungen.
- Nach fünf falschen Anmeldungen gibt es eine Pause. Nach einem Passwortwechsel enden alte Anmeldungen.
- Sonderzeichen im Datenbankpasswort funktionieren.

## 1.0.3

### Neu

- Produktdaten lassen sich bei Open Food Facts nachschlagen.
- Die Marke steht im Bestand und auf der Einkaufsliste vor dem Namen.
- Der Menüpunkt in Home Assistant öffnet die Weboberfläche.

### Behoben

- Die Einkaufsliste rechnet nach dem Auslagern mit dem richtigen Bestand.
- Einmal als gekauft abgehakte Artikel kommen wieder auf die Liste, wenn sie fehlen.
- Geänderter Sollbestand und Idealbestand gelten sofort.
- Die MHD-Seite der Weboberfläche zeigt wieder Produktnamen.
- Buchen und Kopieren gehen in der Weboberfläche auch ohne HTTPS.

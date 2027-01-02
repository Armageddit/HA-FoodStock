# Changelog

## 1.0.9-test1

Zum Ausprobieren: Barcodes mit der Kamera im Browser scannen, zum Beispiel auf einem Tablet.

- Adresse im Browser: `http://<Home-Assistant-IP>:8003`. Nach dem Anmelden auf „Barcode scannen“ tippen und ein Foto machen.
- Einzelheiten stehen unter 1.0.9.

## 1.0.8-test2

- In der Sprachauswahl steht vor jeder Sprache die passende Flagge.
- Auf schmalen Bildschirmen ragt die Kopfzeile nicht mehr über den Rand.

## 1.0.8-test1

Zum Ausprobieren: alles, was unter 1.0.8 und 1.0.7 steht.

- Die Sprachen gibt es zuerst in der Weboberfläche und in Home Assistant. Die App folgt mit Version 0.6.0.
- Für mehrere Barcodes und das Zusammenführen brauchst du die App „FoodStock Test“ 0.5.0. Die bisherige Testversion der App funktioniert weiter.

## 1.0.9

### Neu

- **Barcode scannen im Browser:** Unter der Navigation steht auf jeder Seite der Knopf „Barcode scannen“. Er öffnet die Kamera, und aus dem Foto liest FoodStock den Barcode. Ein bekanntes Produkt ist danach zum Einlagern ausgewählt, samt Packungsgröße. Ein unbekanntes lässt sich gleich anlegen, Name und Marke kommen wenn möglich von Open Food Facts. Das hilft auf Tablets und Handys, auf denen die App nicht läuft.
- **1 verbraucht:** Der Knopf steht jetzt auch neben „Einlagern“ und gilt für das ausgewählte Produkt.
- **Kürzere Adresse:** Im Browser reicht `http://<Home-Assistant-IP>:8000`, das `/ui/` am Ende ergänzt FoodStock selbst.

### Behoben

- Wer dasselbe Produkt zweimal hintereinander einlagerte, setzte damit die gemerkte Packungsgröße auf 1 zurück.

### Gut zu wissen

- Das Foto wird nur im Browser ausgewertet und nicht hochgeladen. Liegen mehrere Barcodes im Bild, gilt der in der Mitte.
- Das MHD trägst du im Browser von Hand ein. Vom Foto lesen kann es nur die App.
- Ein laufendes Kamerabild wie in der App geht im Browser nur über HTTPS, deshalb wird hier fotografiert.

## 1.0.8

### Neu

- **Acht Sprachen:** Die Weboberfläche gibt es jetzt auf Deutsch, Englisch, Französisch, Italienisch, Spanisch, Niederländisch, Japanisch und Koreanisch. Umschalten lässt sie sich oben neben der Darstellung, auch schon vor der Anmeldung. Vor jeder Sprache steht die passende Flagge. Ohne Auswahl gilt die Sprache des Browsers. Die App bekommt die Auswahl mit Version 0.6.0.
- **Sprache in Home Assistant:** Mit der neuen Option „Sprache“ in der Konfiguration des Add-ons erscheinen die Namen der Sensoren, die Tagesmeldung und das Protokoll in einer dieser Sprachen. Ohne Änderung bleiben sie deutsch.
- **Beschriftete Felder in acht Sprachen:** Die Konfiguration des Add-ons ist in der Sprache beschriftet, die du in deinem Home-Assistant-Profil gewählt hast.

### Gut zu wissen

- Die Übersetzungen hat noch kein Muttersprachler geprüft. Klingt etwas falsch, melde es bitte.
- Automationen und Dashboards funktionieren in jeder Sprache weiter: Die Kennungen der Sensoren und ihre Attribute bleiben, wie sie sind. Nur Anzeigename und Einheit wechseln mit der Sprache.
- Was ihr selbst eingetragen habt, wird nicht übersetzt, zum Beispiel Produktnamen und Lagerorte. Auch die Gründe im Verlauf bleiben deutsch. Nur die Einheit „Stück“ wird in der Anzeige übersetzt.
- Ältere Apps funktionieren unverändert und bekommen weiter deutsche Texte.

## 1.0.7

### Neu

- **Mehrere Barcodes pro Produkt:** Einzelflasche und Sechserpack gehören jetzt zum selben Produkt. Jeder Barcode merkt sich, wie viel in seiner Packung ist: Beim Einlagern steht bei der Flasche 1 da und beim Sechserpack 6. Der Bestand zählt weiter in Stück. Ab App 0.5.0.
- **Produkte zusammenführen:** Sind Flasche und Sechserpack schon als zwei Produkte angelegt, macht ein Administrator daraus eins. Bestand, MHD, Verlauf und Barcodes bleiben erhalten, das andere Produkt verschwindet. Im Verlauf steht dann „Zusammengeführt mit …“. Ab App 0.5.0.

### Verbessert

- Die Produktliste lädt schneller, vor allem bei vielen Produkten.
- Antwortet Open Food Facts nur langsam, wartet FoodStock länger auf das Produktbild, statt gleich aufzugeben.

### Gut zu wissen

- Zusammenführen lässt sich nicht rückgängig machen. Name, Soll- und Idealbestand, Lagerort und Bild bleiben die des Produkts, das du behältst. Hat es kein Bild, bekommt es das vom anderen.
- Ist eins der beiden Produkte im Minus und vom anderen noch etwas da, verrechnet FoodStock das miteinander. Abgezogen wird von den Packungen mit dem frühesten MHD, im Verlauf steht es als Korrektur.
- Beim ersten Start legt FoodStock eine Tabelle für die weiteren Barcodes an. Produkte, Bestand und Verlauf bleiben unverändert.
- Eine App vor 0.5.0 funktioniert weiter, kennt aber nur die Packungsgröße der Einzelflasche: Beim Sechserpack schlägt sie die falsche Menge vor, und wer dort „Stück pro Packung“ ändert, ändert es bei der Einzelflasche.

## 1.0.6-test6

- Kleine Verbesserungen an der Anmeldung: „ß“ und „ss“ im Benutzernamen werden unterschieden, und sehr viele Anmeldungen gleichzeitig bremsen sich nicht mehr aus.

## 1.0.6-test5

- Die Anmeldung klappt auch mit Umlauten im Benutzernamen und bei zwei fast gleichen Namen zuverlässig.

## 1.0.6-test4

- **Anmeldung behoben:** Nach jedem Start gilt der Benutzername und das Passwort aus der Konfiguration, auch wenn sie später geändert wurden. Dafür gibt es den Schalter „Administrator: Passwort neu setzen“. In der Testversion ist er eingeschaltet.
- Große und kleine Buchstaben im Benutzernamen und Leerzeichen davor oder danach spielen keine Rolle mehr.

## 1.0.6-test3

- In der Konfiguration hat jedes Feld einen deutschen Namen und eine Erklärung.
- Die Dokumentation beschreibt, was hilft, wenn die Anmeldung nicht klappt.

## 1.0.6-test2

- Die Testversion hat ein eigenes Logo: violett und mit dem Schild „TEST“. So lässt sie sich in Home Assistant und im Browser von der normalen unterscheiden.

## 1.0.6-test1

Zum Ausprobieren: alles, was unter 1.0.6 steht. Dazu gehört die App „FoodStock Test“.

- Die Testversion zeigt jetzt auch Sensoren und eine eigene Tagesmeldung. Sie heißen „FoodStock Test …“ und stören die normalen nicht.

## 1.0.6

### Neu

- **Wartungsaufgaben:** Regelmäßige oder einmalige Arbeiten im Haushalt, zum Beispiel „Wasserfilter wechseln, alle 4 Wochen“. Nach „Erledigt“ rechnet FoodStock den nächsten Termin aus. Im Verlauf steht, wer es wann gemacht hat, und der letzte Eintrag lässt sich zurücknehmen. Ab App 0.4.0, dort in den Einstellungen einschalten.
- **Wartung in Home Assistant:** Fälliges steht in der Tagesmeldung und in zwei eigenen Sensoren. Sie erscheinen erst, wenn es eine Aufgabe gibt.
- **Wartung in der Weboberfläche:** Dort lassen sich Aufgaben ansehen und abhaken. Angelegt werden sie in der App.
- **Stück pro Packung beim Einlagern:** Die Zahl lässt sich direkt beim Einlagern angeben und wird für das nächste Mal gemerkt. Steht sie bei Open Food Facts oder im Namen, wird sie vorgeschlagen, zum Beispiel bei „10 Stück“ oder „6 x 1,5 l“.
- **Beschriftete Felder:** In der Konfiguration des Add-ons hat jedes Feld einen deutschen Namen und eine Erklärung.
- **Passwort vergessen:** Mit dem Schalter „Administrator: Passwort neu setzen“ gilt nach dem Neustart das Passwort aus der Konfiguration. Der Benutzer ist dann wieder aktiv und Administrator.

### Behoben

- **Anmeldung:** Große und kleine Buchstaben im Benutzernamen und Leerzeichen davor oder danach spielen keine Rolle mehr. Nur wenn es schon zwei fast gleiche Namen gibt, muss er genau stimmen. Neue Benutzer brauchen einen Namen, der sich nicht nur darin unterscheidet.

### Gut zu wissen

- Beim ersten Start legt FoodStock zwei Tabellen für die Wartung an. Produkte, Bestand und Verlauf bleiben unverändert.
- In der Weboberfläche ist nach dem Update einmal eine neue Anmeldung nötig. Die App bleibt angemeldet.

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

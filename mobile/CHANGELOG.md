# Changelog der App

Der Changelog des Servers steht in `backend/foodstock/CHANGELOG.md`. Frühere Versionen der App sind hier nicht
aufgeführt.

## 0.7.0

Unterwegs ohne Verbindung nach Hause benutzbar. Am Server ändert sich nichts, es reicht 1.0.3.

### Neu

- **Einkaufsliste ohne Verbindung:** Die zuletzt geladene Liste steht da, mit ihrem Stand. Abhaken geht auch dann, bleibt
  nach einem Neustart erhalten und wird gesendet, sobald der Server wieder da ist. Bis dahin steht „wartet noch“ dabei.
- **Ablaufliste und „Start“ ohne Verbindung:** gerechnet aus dem gemerkten Bestand, mit dem heutigen Datum und ohne das,
  was schon ausgelagert ist und noch wartet. Auch die Lagerorte lassen sich ansehen.
- **Neue Produkte unterwegs:** Ist der Server nicht erreichbar und der Barcode auf dem Handy unbekannt, fragt die App beim
  Einlagern selbst bei Open Food Facts. Dort kommt nur der Barcode an, dazu Name und Version der App. Gebucht wird wie
  sonst über die Warteschlange. Gibt es das Produkt auf dem Server inzwischen, gelten dessen Name und Angaben.
- **Produktbilder vorab:** In einem Netz ohne Datenlimit lädt die App fehlende Bilder nach und nach im Hintergrund, zuerst
  von dem, was da ist oder auf der Einkaufsliste steht. Über mobile Daten lädt sie nur, was zu sehen ist. Dafür kommt
  die Berechtigung dazu, den Zustand des Netzes zu sehen. Android fragt danach nicht.
- **Foto zuschneiden:** nach der Aufnahme beim Einlagern und später auf der Produktseite.

### Behoben

- **Geräte ohne Blitz**, zum Beispiel viele Tablets: Der Knopf für das Licht ist dort nicht mehr zu sehen. Er startete
  die Kamera jedes Mal neu.
- **Sehr lange Namen aus Open Food Facts** werden gekürzt. Bisher konnten sie die App für viele Sekunden anhalten.

### Gut zu wissen

- Ein alter Haken soll nicht für den nächsten Einkauf gelten. Lagerst du das Produkt später selbst ein, kommt er immer
  davor an. Hat ein anderes Handy es inzwischen eingelagert, lässt die App ihn weg. Das erkennt sie nur bei einem Server
  ab 1.0.5 und nur, solange davon noch etwas da ist. Ist schon wieder alles verbraucht, kann das Produkt als gekauft auf
  der Liste stehen. Dann nimm den Haken weg.
- Rezeptideen brauchen weiter eine Verbindung, den Text dafür schreibt der Server.
- Nach dem Update fehlt die Einkaufsliste ohne Verbindung, bis die App einmal beim Server war.

## 0.6.0

### Neu

- **Acht Sprachen:** Deutsch, Englisch, Spanisch, Französisch, Italienisch, Japanisch, Koreanisch und Niederländisch.
  Umschalten geht in den Optionen und schon auf der Anmeldeseite, auch beim Einrichten der Serveradresse. Jede Sprache
  steht dort mit Flagge und eigenem Namen. Es gilt sofort, was schon eingegeben ist, bleibt stehen.
- **Wie das Handy:** Ohne Auswahl nimmt die App die Sprache des Handys. Ist das keine der acht, gilt Englisch.
  Steht dein Handy nicht auf Deutsch, ist die App nach dem Update also nicht mehr deutsch, bis du es umstellst.
- **Datum und Mengen je Sprache:** Englisch steht der Monat als Wort da (`2 Jan 2027`), damit niemand Tag und Monat
  verwechselt. Aus „3 Stück“ wird zum Beispiel „3 pcs“. Gespeichert wird beides wie bisher.
- **Meldungen des Servers** kommen ab Server 1.0.8 in der Sprache der App. Ältere Server antworten weiter auf Deutsch.

### Gut zu wissen

- Kein Muttersprachler hat die sieben Übersetzungen bisher geprüft.
- Nicht übersetzt wird, was jemand eingetippt hat: Produkte, Lagerorte, Aufgaben, Gründe und eigene Einheiten.
- Was schon auf dem Handy wartet, bleibt erhalten. Stand dort eine deutsche Fehlermeldung, bleibt sie deutsch.
- Das MHD auf einer Packung erkennt die App genauso wie vorher. Die Sprache der App spielt dafür keine Rolle.

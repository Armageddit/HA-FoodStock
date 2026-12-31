# Regeln für KI-Agenten

FoodStock verwaltet Lebensmittel: ein Backend für Home Assistant und eine Android-App.
Diese Regeln gelten für jeden Agenten, der hier arbeitet. Der Eigentümer des Projekts entscheidet.

## Backend und App bleiben getrennt

- Backend: `backend/foodstock`, App: `mobile`.
- Änderungen an beiden kommen in getrennte Branches und getrennte Pull Requests.
- Nur ändern, was zur Aufgabe gehört.

## Nichts geht verloren

- Nichts ungefragt löschen, überschreiben oder verwerfen, auch keine nicht gespeicherten Änderungen.
- Kein Force-Push, die Git-Historie wird nicht umgeschrieben.
- Keine Passwörter, Schlüssel oder anderen Zugangsdaten ins Repository.

## Was ohne Rückfrage geht

- Auf Arbeitsbranches: committen, hochladen, Arbeitsbranches untereinander zusammenführen und Pull
  Requests als Entwurf anlegen.
- Nach `main` kommt etwas nur mit ausdrücklicher Zustimmung des Eigentümers.

## Vor `main`

1. Alle automatischen Tests bestehen.
2. Ein unabhängiger Agent, der den Code nicht geschrieben hat, hat ihn geprüft. Bei Anmeldung,
   Rechten und Netzwerkzugriffen prüft er auch die Sicherheit.
3. Der Eigentümer hat getestet: Änderungen an der App auf dem Handy, Änderungen am Backend auf dem
   Testserver.
4. Der Eigentümer hat zugestimmt.

Reine Textänderungen, etwa an der Dokumentation, brauchen nur Punkt 4.

Tests und Prüfung gelten nur für genau den Stand, der geprüft wurde. Nach einer Änderung laufen die
automatischen Tests vollständig neu. Prüfer und Eigentümer sehen sich nur an, was sich geändert hat.
Ist eine Prüfung nicht möglich, wird das gesagt und nicht übergangen.

## Ehrlich berichten

- Geplant, gebaut, getestet, geprüft, freigegeben und in `main` sind verschiedene Dinge und werden
  auch so benannt.
- Was nicht getestet wurde, steht dabei. Behauptungen beruhen auf einem sichtbaren Ergebnis.

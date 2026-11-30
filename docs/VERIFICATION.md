# Prüfprotokoll der Abgabevorbereitung

**Stand:** 30. November 2026  
**Umgebung:** macOS, Flutter 3.47.7, Dart 3.13.5

## Ergebnis

| Prüfung | Ergebnis |
|---|---|
| Dart-Formatierung | Erfolgreich, keine abweichend formatierten Quelldateien |
| Statische Analyse Shared-Paket | Keine Befunde |
| Statische Analyse Backend | Keine Befunde |
| Statische Analyse Flutter-Client | Keine Befunde |
| Backend-Tests | **31 erfolgreich** |
| Flutter-Widget-Tests | **30 erfolgreich** |
| Gesamte automatisierte Tests | **61 erfolgreich** |
| Release-Web-Build | Erfolgreich, `client/build/web` erstellt |
| OpenAPI-Validierung | Keine Validierungsfehler |
| Shell-Syntax der Skripte | Erfolgreich mit `bash -n` geprüft |
| Einrichtung aus frischem Projektstand | Erfolgreich in einem separaten, leeren Ordner |
| Isolierter Backend-Durchlauf | **23 erfolgreiche HTTP-Prüfungen** |
| Versionierter Projektinhalt | Keine lokale Datenbank, Sicherungen, Sitzungen oder SDK-/Build-Artefakte |
| Start aus frischem Projektstand | Backend und Frontend erreichbar, Ersteinrichtung erschien |
| GitHub-Actions-Lauf unter Ubuntu | **Erfolgreich**, `setup.sh` und `check.sh` vollständig durchlaufen |

Die Formatierung, Analyse, API-Tests, Widget-Tests und der Web-Build werden mit
`./scripts/check.sh` ausgeführt. Das Skript bricht bei einem fehlerhaften Schritt
ab. Der abschließende Lauf war erfolgreich. Der Web-Build meldete einen Hinweis
auf eine nicht eingebundene Cupertino-Icon-Schrift. Der Build lief trotzdem
erfolgreich durch. Die Oberfläche verwendet Material-Icons.

## Abgedeckte Abläufe

Die API-Tests prüfen Anmeldung, einmalige Ersteinrichtung, Rollen und
Sitzungswiderruf. Fundstücke werden mit gültigen und ungültigen Bildern angelegt.
Eigene Einträge können bearbeitet und gelöscht werden. Fremde Änderungen werden
verweigert. Ansprüche sind nur für die berechtigten Rollen sichtbar. Gleichzeitige
Entscheidungen ergeben höchstens einen angenommenen Anspruch.

Die Tests unterscheiden Besitzerzuordnung und tatsächliche Übergabe. Sie prüfen
`returnedAt`, die eigene Übersicht, Archivzugriff und die Speicherung über einen
Neustart. Chats sind nur für Einsteller und bestätigten Besitzer verfügbar.
Testreset und Löschen entfernen die zugehörigen Ansprüche und Chatnachrichten,
aber keine Vorgänge anderer Gegenstände. Ein verspäteter Netzwerkabschluss darf
einen inzwischen gelöschten Chat nicht wieder sichtbar machen.

Widget-Tests prüfen Formulare, Bestätigungsdialoge, Abbruch, Fehlermeldungen,
Nachladen, Sitzungsablauf und Anzeigen auf einem Smartphone-Bildschirm. Filter
für Fundort und Status sowie die nachträgliche Bearbeitung ohne neues Foto sind
in die Prüfung einbezogen.

## Einrichtung aus einem frischen Projektstand

Ich habe den Projektstand in einen separaten, leeren Ordner übertragen und dort
geprüft, dass die Skriptdateien ausführbar sind und keine lokale Datenbank
mitkommt. `./scripts/setup.sh` konnte alle Abhängigkeiten auflösen.
Ein Backend startete auf einem automatisch vergebenen freien Port mit einer
neuen, leeren Datenbank. Es verwendete die reguläre Passwortverarbeitung,
nicht die beschleunigte Testkonfiguration der API-Unit-Tests.

Über HTTP habe ich folgenden Ablauf erfolgreich durchlaufen: erstes Admin-Konto
anlegen, zwei Mitglieder anlegen und anmelden, Foto hochladen, Fundstück ohne
Bildverlust bearbeiten, Anspruch senden und annehmen, Archiv lesen, Nachricht
senden und lesen, tatsächliche Übergabe bestätigen, Testreset durchführen,
alten Chatzugriff ablehnen, erhaltenes Foto lesen und eigenen Eintrag löschen.
Den temporären Server habe ich anschließend beendet. Die vorhandene lokale
Vereinsdatenbank und ihre Konten blieben dabei unverändert.

Zusätzlich habe ich den Projektstand in einem zweiten leeren Ordner eingerichtet
und dort Backend und Frontend über die Startskripte hochgefahren. Beide waren
unter den dokumentierten Adressen erreichbar, und die Oberfläche zeigte bei
leerer Datenbank die einmalige Ersteinrichtung des Admin-Kontos.

## Grenzen des Nachweises

- Geprüft habe ich lokal unter macOS und über GitHub Actions unter Ubuntu. Einen
  Windows-Lauf behaupte ich damit nicht.
- Ein öffentliches Deployment habe ich nicht durchgeführt. Die Anwendung läuft
  bisher nur lokal.
- Der echte Datei-Auswahldialog wird durch Widget-Mocks nicht vollständig geprüft.
  Vor dem Vortrag teste ich die Fotoauswahl im verwendeten Browser nochmals
  manuell.
- Ein automatisierter HTTP-Durchlauf ist keine vollständige browserübergreifende
  End-to-End-Prüfung der Oberfläche.

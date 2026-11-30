# Digitales Fundbüro für einen Fußballverein

**Autor:** Tim Firmenich · **Modul:** Projekt Web-Entwicklung · **Dokumentationsstand:** 30. November 2026

[![Qualitätssicherung](https://github.com/timfirmenich/digitales-fundbuero/actions/workflows/check.yml/badge.svg)](https://github.com/timfirmenich/digitales-fundbuero/actions/workflows/check.yml)

Das digitale Fundbüro ist eine Flutter-Web-Anwendung mit eigenem Dart-Backend.
Vereinsmitglieder können gefundene Gegenstände melden, nach Fundsachen suchen und
mit einer privaten Nachricht einen Besitzanspruch stellen. Nach dessen Annahme
vereinbaren die Beteiligten im Übergabe-Chat Ort und Zeitpunkt der Rückgabe.
Die Anwendung verbindet damit einen konkreten Vereinsalltag mit einer nachvollziehbaren
Client-Server-Architektur.

Diese README ist die technische Projektdokumentation. Das
[AI Engineering Journal](AI_ENGINEERING_JOURNAL.md) dokumentiert KI-Unterstützung
und kritische Reflexion. Aktuelle Prüfungen stehen im
[Prüfprotokoll](docs/VERIFICATION.md).
Die vollständige HTTP-Schnittstelle ist in [api.yaml](api.yaml) beschrieben.

Meine eigene Programmierarbeit umfasste insbesondere die Filterlogik, das
Fundstück-Datenmodell und die clientseitige Formularvalidierung. Außerdem habe
ich KI-generierte Codevorschläge geprüft, überarbeitet und an die fachlichen
Anforderungen angepasst. KI unterstützte weitere Implementierungen, Tests und
das Refactoring. Die Zuordnung bezieht sich auf meine Beiträge in diesen
Bereichen, nicht auf die alleinige Erstellung vollständiger Dateien.

Dokumentation und KI-Journal habe ich selbst erstellt, mit KI-Unterstützung
als Formulierungshilfe. Dabei dienten auch KI-generierte Gliederungs- und
Textentwürfe als Ausgangspunkt. Die Prüfung und Überarbeitung der Inhalte
lagen bei mir. Die Unterstützung wird im Journal eingeordnet.

**Inhalt:** [1 Ausgangssituation](#1-ausgangssituation-ziel-und-abgrenzung) ·
[2 Anforderungen](#2-anforderungen-und-umsetzungsstand) ·
[3 Technische Mittel](#3-technische-mittel) ·
[4 Architektur](#4-architektur-und-verantwortlichkeiten) ·
[5 Datenmodell](#5-datenmodell-und-dauerhafte-speicherung) ·
[6 Rollen und Zugriff](#6-rollen-anmeldung-und-zugriffsregeln) ·
[7 Lebenszyklus](#7-lebenszyklus-eines-fundstücks) ·
[8 Bilder und Chat](#8-bilder-chat-und-fehlerbehandlung) ·
[9 Einrichtung und Betrieb](#9-einrichtung-konfiguration-und-betriebsgrenzen) ·
[10 Qualitätssicherung](#10-qualitätssicherung-und-reproduzierbarkeit) ·
[11 Fazit](#11-fazit-und-weiterentwicklung)

## 1. Ausgangssituation, Ziel und Abgrenzung

Im Fußballverein werden Fundsachen bisher vom Trainerstamm eingesammelt. Die
Suche nach Besitzern erfolgt anschließend über verschiedene WhatsApp-Gruppen.
Informationen sind dadurch nach Mannschaften verteilt, Fotos und Beschreibungen
werden mehrfach versendet, und der aktuelle Bearbeitungsstand ist nicht zentral
ersichtlich. Die Idee entstand aus diesem tatsächlichen Problem im eigenen Verein.

Die Anwendung schafft einen gemeinsamen Bestand für einen Verein. Jeder
angemeldete Nutzer kann einen Fund einstellen. Potenzielle Besitzer geben
Erkennungsmerkmale an, die anschließend von der einstellenden Person oder einem
Admin geprüft werden. Die Software entscheidet nicht automatisch über Eigentum.
Sie unterstützt die menschliche Prüfung und die Organisation der Übergabe.

Eine allgemeine Vereinsverwaltung, Verkauf, Bezahlung und mehrere voneinander
getrennte Vereine gehören nicht zum Umfang. Der Stand ist ein lokal ausführbarer
Prototyp. Ein Produktivbetrieb und Lasttests wurden nicht umgesetzt.

## 2. Anforderungen und Umsetzungsstand

Funktionale Anforderungen ergeben sich aus dem Project Proposal. Die Must-Kriterien
bilden den notwendigen Kern, die Should-Kriterien ergänzen Suche, eigene Vorgänge
und die Nutzung auf kleinen Bildschirmen. Can-Kriterien sind optionale Erweiterungen.
Die folgende Übersicht stellt die Anforderungen dem erreichten Stand gegenüber.

| Kriterium | Umsetzung im vorliegenden Stand |
|---|---|
| M1 Anmeldung und Berechtigungen | Konten, Rollen, Sitzungen und Backend-Prüfungen |
| M2 Fund erfassen | Pflichtfelder, Fotoauswahl und serverseitige Bildprüfung |
| M3 Übersicht und Details | Offene Liste, vollständige Fotos, Angaben und Status |
| M4 Rückgabe anfragen | Private Erkennungsmerkmale, Entscheidung und Antwort |
| M5 Eigene Einträge verwalten | Bearbeiten offener Einträge, Löschen, tatsächliche Übergabe bestätigen |
| M6 Speicherung | SQLite für Konten, Fotos, Ansprüche und Chat |
| M7 Client-Server-Verbindung | HTTP/JSON, OpenAPI, Lade- und Fehlerzustände |
| S1 Suche und Filter | Suchtext, Kategorie, Fundort und Status in eigenen/archivierten Vorgängen |
| S2 Eigene Vorgänge | „Meine Funde“ sowie gesendete und empfangene Ansprüche |
| S3 Smartphone | Anpassungsfähige Listen, Formulare und Widget-Tests |
| C1 E-Mail-Benachrichtigungen | Optional, nicht umgesetzt |
| C2 Verlustmeldungen | Optional, nicht umgesetzt |

Gegenüber der ursprünglichen Planung dürfen auch Admins
Ansprüche einsehen und bearbeiten. Außerdem beginnt das Archiv bereits bei
Annahme eines Anspruchs. Ein separater Rückgabezeitpunkt verhindert dabei die
Gleichsetzung mit einer tatsächlichen Übergabe. Bilder liegen in SQLite statt
in einzelnen serverseitigen Dateien. Diese Änderungen sind bewusste Entscheidungen
für den umgesetzten Ablauf.

## 3. Technische Mittel

| Technisches Mittel | Aufgabe im Projekt |
|---|---|
| Flutter und Dart | Browseroberfläche und gemeinsame Programmiersprache für Client und Server |
| Shelf und Shelf Router | HTTP-Verarbeitung und Zuordnung der API-Routen |
| SQLite | Relationale, dauerhafte Speicherung ohne separaten Datenbankserver |
| HTTP und JSON | Kommunikation zwischen Browser und Backend |
| Gemeinsames Dart-Paket `shared` | Einheitliche Datenmodelle für beide Seiten |
| OpenAPI in `api.yaml` | Beschreibung der HTTP-Schnittstelle |
| Dart-Testwerkzeuge und Flutter-Widget-Tests | Automatisierte Prüfung von Backend und Oberfläche |
| GitHub Actions | Vorbereitete Automatisierung der Projektprüfungen |

Flutter folgt der Technologieempfehlung des Moduls. Dart auf beiden Seiten erlaubt,
die Modelle gemeinsam zu verwenden. SQLite hält die Einrichtung für den lokalen
Prototyp überschaubar. Die Bibliotheksversionen sind in den Lockdateien der drei
Pakete festgehalten. Die Abwägungen zu Speicherung, Kommunikation und
Berechtigungen werden im Architekturabschnitt begründet.

## 4. Architektur und Verantwortlichkeiten

```mermaid
flowchart LR
    subgraph Browser
      UI[Oberfläche: Seiten, Formulare, Filter]
      API[FundbueroApi]
      UI --> API
    end
    subgraph Backend [Dart-Prozess]
      R[Shelf Router]
      SV[Dienste: Anmeldung, Bildaufbereitung]
      ST[Stores: SQL mit Parametern]
      R --> SV --> ST
    end
    API -->|HTTP: JSON und Bearer-Token| R
    R -->|JSON oder JPEG| API
    ST --> D[(SQLite)]
```

`client/` enthält Oberfläche, Formulare und HTTP-Zugriff. `server/` enthält
Routen, Berechtigungsprüfung, Geschäftsregeln und Datenzugriff. `shared/` enthält
gemeinsame Datenmodelle für Konten, Fundsachen, Ansprüche und Chatnachrichten.
Diese Aufteilung vermeidet unterschiedliche Feldnamen und Statusdefinitionen
zwischen Client und Server. Ein automatisch generierter API-Client wird nicht
verwendet. `FundbueroApi` bildet die benötigten Endpunkte bewusst überschaubar ab.

Der Browser hat keine direkte Datenbankverbindung. Verbindliche Rechteprüfungen
liegen im Backend. Stores kapseln SQL, Dienste Anmeldung und Bildaufbereitung.
Das Schema gehört keinem einzelnen Store: Alle vier arbeiten auf derselben
Verbindung, deshalb liegen Tabellen, Indizes und Migrationen zusammen in
`server/lib/database_schema.dart`.

Wiederkehrende Client-Bausteine sind `LoadingState` für Laden und Fehler,
`ItemCard` für Fundstück-Kacheln und `RetryMessage` für erneute Ladeversuche.
`LoadingState` verwirft Antworten überholter Aufrufe.

Beispielsweise sendet der Client beim Stellen eines Anspruchs nur die Nachricht
an `POST /api/items/{id}/claims`. Der Server ermittelt die anfragende Person aus
der Sitzung, prüft den Zustand des Fundstücks und speichert die Anfrage.
Anschließend erhält der Client eine JSON-Antwort mit ID und Status. Vom Browser
mitgeschickte fremde Benutzer-IDs oder ein vorgetäuschter Status werden nicht
als maßgebliche Angaben übernommen.

### Wesentliche Architekturentscheidungen

| Entscheidung | Verworfene Alternative | Begründung |
|---|---|---|
| Chat lädt alle vier Sekunden über HTTP nach | WebSockets | Für zwei Beteiligte reicht die kurze Verzögerung aus. Polling benötigt keine dauerhafte Verbindung. Bei vielen gleichzeitigen Chats wäre die Last neu zu bewerten. |
| Gemeinsames Paket `shared/` | Modelle je Seite getrennt pflegen oder API-Client generieren | Feldnamen und Statuswerte können nicht auseinanderlaufen. Ein Generator wurde für den überschaubaren Schnittstellenumfang nicht eingesetzt. |
| Fotos als BLOB in SQLite | Separate Dateien | Bild und Metadaten werden gemeinsam gespeichert und gelöscht. |
| Sitzungstoken nur als SHA-256-Hash gespeichert | Token im Klartext | Wer die Datenbankdatei liest, kann damit keine fremde Sitzung übernehmen. |
| Entscheidung über Ansprüche in einer Transaktion, zusätzlich eindeutiger Teilindex | Prüfung nur im Anwendungscode | Zwei gleichzeitige Annahmen für dasselbe Fundstück können auch bei parallelen Anfragen nicht beide gelten. Die Datenbank setzt die Regel durch, nicht nur der Code. |
| Archiv ab Annahme, eigener Rückgabezeitpunkt | Annahme als Rückgabe werten | `returnedAt` dokumentiert die bestätigte Aushändigung getrennt von der Zuordnung. |
| Rechteprüfung in jeder Route | Nur Buttons ausblenden | Direkte HTTP-Anfragen müssen ebenfalls geprüft werden. |

## 5. Datenmodell und dauerhafte Speicherung

SQLite speichert fünf fachliche Bereiche in den Tabellen `users`, `sessions`,
`items`, `claims` und `chat_messages`. Benutzer besitzen Rollen und einen
Kontostatus. Fundstücke verweisen auf ihre Ersteller. Ein Anspruch verbindet
einen Gegenstand mit einem Antragsteller und enthält Nachricht, Entscheidung,
Antwort und Zeitpunkte. Chatnachrichten verweisen auf Anspruch und Absender.

Fotos liegen als BLOB beim Fundstück. Die Datenbank entsteht unter
`server/data/fundbuero.sqlite`. Neustarts erhalten die Daten. Neue Spalten werden
beim Öffnen additiv ergänzt, sodass bestehende Einträge erhalten bleiben.

Fremdschlüssel sind aktiviert. Beim Löschen eines Fundstücks werden zugehörige
Ansprüche und deren Nachrichten mit entfernt. Konten werden im normalen
Admin-Ablauf deaktiviert statt gelöscht, damit vorhandene Zuordnungen bestehen
bleiben. Datenbankdateien, lokale Sicherungen und Sitzungen gehören nicht ins
Repository oder Abgabearchiv. Für eine manuelle Sicherung sollten beide Prozesse
beendet und anschließend die Datenbankdatei kopiert werden.

## 6. Rollen, Anmeldung und Zugriffsregeln

| Aktion | Berechtigung |
|---|---|
| Offene Fundstücke ansehen, Fund melden | Angemeldete Mitglieder und Admins |
| Eigenen offenen Eintrag bearbeiten | Ersteller und Admins |
| Fundstück löschen | Ersteller und Admins |
| Besitzanspruch stellen | Angemeldete Person bei einem fremden offenen Fundstück |
| Anspruch lesen | Antragsteller, Ersteller, Admins |
| Anspruch entscheiden und Übergabe bestätigen | Ersteller oder Admin |
| Privaten Übergabe-Chat lesen und schreiben | Ersteller und bestätigter Besitzer |
| Alle archivierten Einträge auflisten | Admins |
| Eigene archivierte Einträge ansehen | Ersteller über „Meine Funde“ |
| Konten und Testreset verwalten | Admins |

Passwörter werden mit individuellem Salt und PBKDF2-HMAC-SHA256 mit 600.000
Iterationen verarbeitet. Zufällige Sitzungstokens werden ausschließlich als
SHA-256-Hash serverseitig gespeichert. Sitzungen laufen spätestens nach zwölf
Stunden ab. Der Browser hält sein Token nur im Arbeitsspeicher. Nach einem
vollständigen Neuladen ist daher eine neue Anmeldung notwendig.

Rollenänderungen, Sperrungen und Passwortänderungen widerrufen betroffene
Sitzungen. Ein Admin kann sich nicht selbst sperren oder herabstufen. Das eigene
Passwort wird mit Kenntnis des bisherigen Passworts geändert. Die einmalige
Admin-Einrichtung und konkurrierende Verwaltungsaktionen werden auch im Backend
abgesichert.

## 7. Lebenszyklus eines Fundstücks

Ein neu angelegter Gegenstand ist **offen**. Jeder Nutzer kann höchstens einen
Anspruch dazu stellen. Für selbst eingestellte Gegenstände ist das nicht erlaubt.
Wird ein Anspruch angenommen, werden andere offene Ansprüche dieses Gegenstands
in derselben Transaktion abgelehnt. Ein zusätzlicher Datenbankindex verhindert,
dass mehrere Ansprüche gleichzeitig angenommen sind.

Mit der Annahme ist der Besitzer zugeordnet. Der Gegenstand verschwindet aus der
offenen Liste und erscheint im Admin-Archiv. Ersteller sehen ihn weiterhin unter
„Meine Funde“. Das Archiv nennt Einsteller und bestätigten Besitzer. Dieser
Zustand bedeutet noch nicht, dass die Übergabe bereits erfolgt ist.

Nach der tatsächlichen Aushändigung bestätigt der Ersteller oder ein Admin die
Übergabe. Der Server setzt einen eigenen Zeitpunkt `returnedAt`. Die Anzeige
lautet anschließend **Zurückgegeben**. Der archivierte Verlauf bleibt erhalten.
Zugeordnete Gegenstände können nicht mehr inhaltlich bearbeitet werden, damit
Erkennungsmerkmale nicht nachträglich verändert werden. Offene eigene Einträge
können dagegen einschließlich optionalem Foto geändert werden.

## 8. Bilder, Chat und Fehlerbehandlung

Neue Fotos müssen JPEG oder PNG sein und dürfen höchstens 3 MiB sowie 20
Megapixel umfassen. Die Auswahl im Browser ist eine Bedienungshilfe. Der Server
prüft zusätzlich Dateisignatur und tatsächliche Dekodierbarkeit. Er berücksichtigt
die Orientierung, begrenzt die längste Seite auf 1600 Pixel, entfernt EXIF-Daten
und speichert ein JPEG. Die Anzeige erhält das Seitenverhältnis und schneidet
keine Bildteile ab. Vorhandene Fotos bleiben beim Bearbeiten ohne Ersatz erhalten.

Nach der Annahme steht ein privater Übergabe-Chat zur Verfügung.
Nachrichten umfassen 1 bis 2000 Zeichen. Absender und Zeitstempel setzt der Server.
Ein unbeteiligter Admin erhält keinen Chat-Zugriff, obwohl er Anfragen verwalten
darf. Bei alten Einträgen ohne zugeordneten Ersteller ist kein privater Chat
möglich.

Der geöffnete Chat fragt alle vier Sekunden nach neuen Nachrichten. Ein Cursor
enthält die zuletzt gelesene ID. Jede Antwort liefert höchstens 100 Nachrichten.
Weitere Seiten werden bei Bedarf nachgeladen. Nach Verlassen des Chats endet
die Abfrage. WebSockets, Lesebestätigungen und Push-Nachrichten sind nicht enthalten.
Bei fehlgeschlagenem Versand bleibt der Entwurf erhalten. Verspätete Antworten
dürfen einen zwischenzeitlich gelöschten Chat nicht wieder sichtbar machen.

Ladeanzeigen, deaktivierte Speichern-Buttons und verständliche Fehlermeldungen
begleiten Netzwerkaktionen. Der Server verwendet etwa 400 für ungültige Eingaben,
401 für fehlende Anmeldung, 403 für fehlende Rechte, 404 für nicht zugängliche
Ressourcen und 409 für widersprüchliche Zustände. Interne Fehlerdetails werden
nicht an den Browser weitergegeben.

## 9. Einrichtung, Konfiguration und Betriebsgrenzen

### Einrichtung und Start

Vorausgesetzt werden Git, ein aktueller Standardbrowser und ein Flutter SDK mit
Dart. Der Referenzstand verwendet **Flutter 3.47.7 und Dart 3.13.5**. Die
Abhängigkeiten der drei Pakete sind durch ihre `pubspec.lock`-Dateien festgelegt.
Für die erste Installation werden Internetzugriff und Speicherplatz für Flutter-
und Paketartefakte benötigt. Ein separates SQLite-Programm ist nicht erforderlich.
Die native SQLite-Bibliothek wird über das Dart-Paket bereitgestellt.

Unter macOS oder Linux im entpackten Projektordner ausführen:

```bash
./scripts/setup.sh
```

Anschließend zwei Terminals im Projektordner öffnen:

```bash
# Terminal 1: Backend
./scripts/start_server.sh
```

```bash
# Terminal 2: Frontend
./scripts/start_client.sh
```

Frontend: [http://127.0.0.1:3001](http://127.0.0.1:3001)

Backend-Prüfung: [http://127.0.0.1:8082/api/health](http://127.0.0.1:8082/api/health)

Die Skripte finden entweder das lokale SDK der Entwicklungsumgebung oder Flutter
im `PATH`. Ein anderes SDK lässt sich ausdrücklich auswählen:

```bash
export FUNDBUERO_FLUTTER_SDK="/absoluter/pfad/zum/flutter-sdk"
```

Unter Windows können die folgenden Befehle in getrennten Terminals verwendet
werden: im Ordner `server` zuerst `dart pub get` und `dart run bin/server.dart`,
im Ordner `client` zuerst `flutter pub get` und anschließend
`flutter run -d web-server --web-hostname 127.0.0.1 --web-port 3001 --dart-define=API_BASE_URL=http://127.0.0.1:8082`.

### Konfiguration und Grenzen des Betriebs

Die Startskripte verwenden `FUNDBUERO_BACKEND_PORT`, standardmäßig 8082, und
übergeben dieselbe Adresse an den Client. Eine allgemeine Shell-Variable `PORT`
wird dadurch beim Backend-Start nicht versehentlich übernommen. `DATABASE_PATH`
kann auf eine andere Datenbankdatei zeigen. Bei direktem Flutter-Start lässt sich
mit `--dart-define=API_BASE_URL=...` eine andere API-Adresse setzen.

Das Backend bindet an die lokale Loopback-Adresse. Browserzugriffe sind auf
`localhost:3001` und `127.0.0.1:3001` begrenzt. Die CORS-Regel ersetzt keine
Benutzerauthentifizierung. HTTPS, produktives Hosting und eine öffentliche
Ersteinrichtung sind zusätzliche Betriebsaufgaben. Die App benötigt keine
OpenAI-Schlüssel und greift im Betrieb auf keinen KI-Dienst zu.

Im Archiv verbleibt ausdrücklich eine Admin-Testfunktion „Für Test zurücksetzen“.
Nach Bestätigung entfernt sie Ansprüche und Chats des ausgewählten Eintrags sowie
die Übergabebestätigung. Gegenstand, Foto und Ersteller bleiben erhalten. Der
Eintrag wird erneut offen. Andere Fundstücke bleiben unverändert. Diese Funktion
ist für wiederholbare Vorführungen vorgesehen und vor einem echten Einsatz zu
entfernen.

## 10. Qualitätssicherung und Reproduzierbarkeit

```bash
./scripts/check.sh
```

Im letzten lokalen Prüflauf waren 31 Backend-Tests und 30 Widget-Tests erfolgreich.
Auch Formatierung, statische Analyse und Release-Web-Build bestanden. Das
Prüfprotokoll nennt weitere Prüfungen und unterscheidet lokale Nachweise von
noch nicht belegten Betriebsbedingungen.

Der Befehl prüft Formatierung und statische Analyse, führt Backend- und
Flutter-Widget-Tests aus und erstellt einen Web-Build. Tests verwenden eigene
Datenbanken und feste Testkonten. Sie verändern keine lokalen Vereinsdaten.
API-Tests starten einen HTTP-Server auf einem freien Port und prüfen reale
Anfragen einschließlich Rollen, Sitzungswiderruf, Bildvalidierung, Migration,
Anspruchsentscheidungen und Löschkaskaden.

Widget-Tests prüfen Formulare, Fehleranzeigen, Verwaltung, Archiv und Chat,
auch bei schmaler Bildschirmgröße. Mocks kontrollieren Netzwerkantworten. Sie
ersetzen keinen echten System-Dateidialog. Gerade die Fotoauswahl benötigt deshalb
zusätzlich einen manuellen Browserdurchlauf. Ebenso wurden weder alle Browser
noch ein öffentlicher Betrieb vollständig geprüft.

Der Workflow `.github/workflows/check.yml` läuft bei Push, Pull Request und auf
Anforderung. Er installiert das festgelegte Flutter SDK und ruft dieselben
Skripte auf wie lokal. Der Lauf zum hier dokumentierten Stand war unter Ubuntu
erfolgreich, womit Formatprüfung, statische Analyse, beide Testsuiten und der
Web-Build auch außerhalb meiner Entwicklungsumgebung bestätigt sind. Ein
produktives Deployment gibt es weiterhin nicht.

## 11. Fazit und Weiterentwicklung

Der Prototyp bildet einen vollständigen Ablauf vom Fund bis zur bestätigten
Rückgabe ab und macht die Kommunikation zwischen Browser, Server und Datenbank
sichtbar. Die fachliche Entscheidung bleibt bei Menschen. Rollen und Transaktionen
sichern ihre technische Umsetzung ab. Ein nächster Ausbau könnte Benachrichtigungen,
Verlustmeldungen, bessere Suche bei größeren Beständen und eine betrieblich
abgesicherte Bereitstellung umfassen. Die Entwicklung mit KI-Unterstützung und
notwendige Korrekturen werden gesondert und kritisch im Journal nachvollzogen.

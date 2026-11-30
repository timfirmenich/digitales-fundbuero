# AI Engineering Journal

**Projekt:** Digitales Fundbüro · **Autor:** Tim Firmenich  
**Stand:** 30. November 2026

## Einordnung und Quellen

In diesem Journal rekonstruiere ich die wichtigen KI-Interaktionen aus meinem
Projektchat und ordne die Ergebnisse kritisch ein.
Es ist kein lückenloses, nachträglich erzeugtes Entwicklungsprotokoll. Wo keine
Zeitmessung, Commit-Historie oder unabhängige Prüfung vorliegt, wird diese auch
nicht behauptet. Die Prompts gebe ich sinngemäß wieder: Ich habe sie für dieses
Journal in vollständige Sätze gefasst, inhaltlich aber nicht verändert. Im
Originalverlauf waren sie knapper und kleingeschrieben. Längere KI-Antworten fasse
ich ebenfalls sinngemäß zusammen.

Verwendet wurden zwei KI-Programmierassistenten: Codex während der Entwicklung
und Claude Code für eine abschließende strukturelle Überarbeitung. Die drei
vertieften Beispiele betreffen das Projektgerüst, den Foto-Upload und das
Refactoring. Sie zeigen unterschiedliche Vorteile, Fehler und notwendige Nacharbeit.
Für die früheren Codex-Interaktionen liegt keine verlässlich dokumentierte
Modellkennung vor. Deshalb wird keine nachträglich angenommene Modellversion
eingetragen. KI wurde als Werkzeug bei Entwicklung, Tests, Refactoring und
Dokumentation eingesetzt. Die fertige Anwendung selbst benötigt keinen KI-Dienst
und keine KI-API-Schlüssel.

## Persönliche Bewertung und Eigenanteil

Meine eigene Programmierarbeit umfasste insbesondere die Filterlogik, das
Fundstück-Datenmodell und die clientseitige Formularvalidierung. Außerdem habe
ich KI-generierte Codevorschläge geprüft, überarbeitet und an die fachlichen
Anforderungen angepasst. Die folgende Zuordnung beschreibt meine Beiträge
innerhalb dieser Bereiche, nicht die alleinige Erstellung vollständiger Dateien.

| Eigener Beitrag | Bezug im Code |
|---|---|
| Filterlogik für Suche, Fundort, Kategorie und Status | `client/lib/item_filters.dart` |
| Gestaltung und Umsetzung des Fundstück-Datenmodells | `shared/lib/fund_item.dart` |
| Prüfung von Pflichtfeldern und erforderlichem Foto vor dem Absenden | `client/lib/item_form.dart` |
| Prüfung und Überarbeitung von KI-Codevorschlägen | Anpassungen an die fachlichen Anforderungen und vorhandene Implementierung |

Dokumentation und KI-Journal habe ich selbst erstellt, mit KI-Unterstützung
als Formulierungshilfe. Dabei dienten auch KI-generierte Gliederungs- und
Textentwürfe als Ausgangspunkt. Mein Beitrag bestand in der Prüfung und
Überarbeitung sowie der Einordnung meiner Anforderungen und Erfahrungen.

Meine eigene Einschätzung zum Abschluss des Projekts: Das Aufsetzen der
Grundstruktur mit KI hat gut funktioniert. Das Datenmodell habe ich selbst
gestaltet, mit Unterstützung der KI. Bei der Dateiaufteilung und bei den Tests hat
die Unterstützung nur teilweise getragen. Häufig musste ich händisch nachbessern.

Das Projekt ist in Anforderung, Entwurf und fachlicher Ausgestaltung meine
Arbeit. Ich habe entschieden, welches Problem gelöst wird, wie die Rollen
zugeschnitten sind, welche Zustände ein Fundstück durchläuft und wann etwas
fertig ist. Mehrfach habe ich KI-Vorschläge verworfen, weil sie den Vereinsalltag
falsch abgebildet haben. Neben meiner eigenen Programmierarbeit sind weitere
Teile der Implementierung mit KI-Unterstützung entstanden.

Eine Prozentangabe zum selbst geschriebenen Code mache ich bewusst nicht. Der
Verlauf enthält umfangreiche durch Codex erzeugte und veränderte
Implementierungen, beispielsweise für Foto-Upload, Konten, Ansprüche, Archiv und
Chat. Hinzu kommt die strukturelle Überarbeitung, die vollständig von Claude
umgesetzt wurde (Beispiel 3). Daneben steht Arbeit außerhalb des Chats, die
nirgends protokolliert ist. Ohne Versionshistorie wäre jede Zahl geschätzt, und
eine geschätzte Zahl ist keine Dokumentation.

Zu meinem Beitrag gehören neben den genannten Codebereichen die Anforderungen, die ich vorgegeben habe, die
reale Problemsituation, meine schrittweisen fachlichen Korrekturen, meine
Rückmeldungen nach manuellen Versuchen und die Entscheidung, welche Funktionen
überhaupt gebraucht werden. Eine vollständige KI-Antwort ist damit weder
automatisch meine eigene Implementierungsarbeit noch automatisch ein korrektes
Ergebnis. Mein Lerngewinn muss sich auch daran zeigen, dass ich Datenmodell,
Berechtigungen und Datenfluss erklären kann.

## Überblick zum KI-Einsatz

| Einsatzbereich | Art der Unterstützung und Prüfung |
|---|---|
| Projektstart | Gerüst, Paketaufteilung und Startskripte mit Codex, geprüft durch lokale Starts und Erreichbarkeit |
| Datenmodell und Fachlogik | Unterstützung bei Modellen, SQL und Umsetzung, abgeglichen mit Vereinsabläufen und Rollen |
| Funktionsentwicklung | KI-Unterstützung bei Fotos, Konten, Ansprüchen, Archiv und Chat, geprüft durch manuelle Versuche und Tests |
| Qualitätssicherung | Testentwürfe, Fehlersuche und Regressionstests, Ergebnisse inhaltlich kontrolliert |
| Refactoring | Strukturelle Prüfung und Umsetzung durch Claude Code, gegen die bestehende Testsuite geprüft |
| Dokumentation | Unterstützung bei Formulierungen sowie Gliederungs- und Textentwürfen, anschließend geprüft und überarbeitet |

Die fachlichen Anforderungen kamen aus dem Vereinsalltag. Dazu gehörten die
Entscheidungsrechte des Erstellers und private Erkennungsmerkmale. Bei Archivierung
und Rückgabe musste zwischen einem angenommenen Anspruch und der bestätigten
Aushändigung unterschieden werden. Der Kriterienabgleich führte deshalb zur
Ergänzung von `returnedAt`.

Auch außerhalb der drei Beispiele war Nacharbeit notwendig. Fotos wurden zunächst
abgeschnitten dargestellt. Tests mussten an die gewünschten Rollen angepasst
werden. Im Chat durfte eine verspätete Netzwerkantwort einen bereits gelöschten
Verlauf nicht wiederherstellen. Diese Punkte wurden an fachlichen Anforderungen,
manuellen Versuchen und gezielten Tests geprüft. Die Anwendung selbst verwendet
keinen KI-Dienst.

## Beispiel 1: Anforderungen und Grundstruktur

**Phase:** Anforderungen, Architektur und Projektstart im Oktober 2026.

**KI-System:** Codex.

**Kontext:** Fundsachen werden im Verein über verschiedene WhatsApp-Gruppen
zugeordnet. Ich brauchte eine zentrale Anwendung mit nachvollziehbarer
Client-Server-Kommunikation. Das konkrete Problem und den Vereinsbezug
habe ich eingebracht.

**Vorher selbst versucht oder überlegt:** Die Problemstellung und der Vereinsbezug standen fest, ebenso die Wahl von Flutter aus der Modulempfehlung. Offen war, wie Client, Backend und Datenbank konkret zusammengesetzt werden.

**Mein Prompt (sinngemäß):** „Richte das Projekt in einem neuen Ordner ein und setze die Grundstruktur auf: Flutter-Client, Dart-Backend und ein gemeinsames Modellpaket. Beide Teile sollen sich anschließend lokal starten lassen.“

**KI-Ergebnis:** Ein Projekt mit Flutter-Client, Dart-Backend, gemeinsamem
Modellpaket, SQLite und Startskripten wurde angelegt. Die Grundstruktur ersparte
wiederkehrende Einrichtungsarbeit und schuf früh einen lauffähigen Ausgangspunkt.

**Überprüfung und Nacharbeit:** Start und erste Abläufe wurden ausprobiert. API- und
Widget-Tests kamen hinzu. Das Bereitstellen sichtbarer Terminals funktionierte
nicht zuverlässig über die App-Steuerung. Ich habe deshalb konkrete
Startbefehle verlangt. Ein weiterer Fehler betraf den Backend-Port. Die Konfiguration
wurde anschließend über eine projektspezifische Variable vereinheitlicht.

**Übernommen, verändert oder verworfen:** Übernommen wurde das Gerüst aus Flutter-Client, Dart-Backend, gemeinsamem Modellpaket und Startskripten. Verändert wurde die Portkonfiguration: Die KI hatte eine allgemeine Variable verwendet, die mit anderen Shell-Variablen kollidierte. Sie wurde durch eine projektspezifische ersetzt. Verworfen wurde die Zusage, Terminals selbst zu öffnen. Stattdessen wurden konkrete Startbefehle verlangt.

**Bewertung:** Die KI war beim technischen Gerüst hilfreich. Ihre Aussage, ein
Projekt sei eingerichtet oder gestartet, ersetzte jedoch nicht die Kontrolle,
welcher Prozess unter welcher Adresse tatsächlich erreichbar war.

## Beispiel 2: Foto-Upload und Grenzen automatisierter Tests

**Phase:** Implementierung und Debugging.

**KI-System:** Codex.

**Kontext:** Die Fotoauswahl verbindet Browser, Flutter-Plugin und Backend. Zu prüfen
war, warum der reale Ablauf trotz erfolgreicher Mock-Tests scheiterte.

**Vorher selbst versucht oder überlegt:** Der Upload war bereits implementiert und sah vollständig aus. Ich hatte ihn im Browser ausprobiert und nur eine unverständliche Fehlermeldung erhalten.

**Mein Prompt (sinngemäß):** „Der Foto-Upload funktioniert nicht. Es erscheint die Meldung, die Datei könne nicht geöffnet werden, und zwar schon, bevor überhaupt eine Datei ausgewählt wurde. Finde die tatsächliche Ursache und mach die Fehlermeldung aussagekräftig.“

**KI-Ergebnis:** Fotoauswahl, Vorschau, Übertragung und serverseitige
Normalisierung waren implementiert. Die allgemeine Fehlermeldung verdeckte
jedoch, dass bereits das neue Dateiauswahl-Plugin nicht im laufenden
Frontend-Prozess registriert war.

**Überprüfung und Nacharbeit:** Ich habe den Fehler beim echten Browserversuch
entdeckt. Ein vollständiger Neustart des Frontends war notwendig. Die
Fehlermeldung wurde präzisiert. Die vorherigen Widget-Tests verwendeten eine
nachgebildete Dateiauswahl und hatten diesen tatsächlichen Systemdialog nicht
geprüft. Zusätzlich wurden zu große HTTP-Anfragen zunächst nicht sauber
beantwortet. Das Lesen und Verwerfen übergroßer Bodies wurde korrigiert.

**Übernommen, verändert oder verworfen:** Übernommen wurden Auswahl, Vorschau und die serverseitige Normalisierung. Verändert wurde die Fehlermeldung, weil sie die eigentliche Ursache verdeckte. Zusätzlich nachgearbeitet: Das Frontend musste vollständig neu gestartet werden, damit das Dateiauswahl-Plugin registriert war, und übergroße HTTP-Anfragen wurden zunächst nicht sauber beantwortet.

**Bewertung:** Ein grüner Testlauf beweist nur das getestete Verhalten. Die KI
hatte den funktionalen Umfang zunächst zu umfassend als fertig beschrieben.
Manuelle End-to-End-Versuche waren erforderlich, gerade an der Grenze zwischen
Browser, Plugin und Betriebssystem.

## Beispiel 3: Clean-Code-Überarbeitung

**Phase:** Refactoring nach Abschluss der Funktionsentwicklung.

**KI-System:** Claude (Claude Code). Anders als die übrigen
Beispiele stützt sich dieses auf eine unmittelbar protokollierte Sitzung, nicht
auf eine Rekonstruktion.

**Kontext:** Die geplanten Kernfunktionen waren umgesetzt und durch die
vorhandene Testsuite geprüft. Offen war für mich, ob der Code auch strukturell
standhält. Dafür habe ich eine unabhängige Prüfung
gegen Clean-Code-Regeln eingeholt.

**Vorher selbst versucht oder überlegt:** Ich hatte bereits festgehalten,
dass die Aufteilung in Dateien nur teilweise gelungen war. Welche Stellen konkret betroffen sind, war nicht systematisch
erfasst.

**Mein Prompt (sinngemäß):** „Prüfe den fertigen Code gegen Clean-Code-Regeln und bewerte ihn mit konkreten Belegstellen statt eines allgemeinen Urteils. Setze die Befunde anschließend um.“

**KI-Ergebnis:** Acht Befunde, jeweils mit Belegstelle und Messwert: eine
Verschachtelungstiefe von 25 Ebenen in `home_page.dart` mit einer 262 Zeilen
langen `build`-Methode, dieselbe Lade- und Fehlerlogik in sechs Dateien, zweimal
handgebaute Fundstück-Kacheln, ein 79-Zeilen-Dialog entgegen der eigenen
Dateikonvention, zwei Boolean-Flags für drei sich ausschließende Listenansichten,
wiederholte Zahlenliterale, ein Schema, das vollständig im `ItemStore` lag,
und eine Navigationslogik mit fest angenommenen Reiter-Indizes.

**Überprüfung und Nacharbeit:** Nach jeder Änderungsgruppe lief `./scripts/check.sh`
vollständig durch. Zwei Vorschläge wurden während der Umsetzung verworfen: Die
beiden Fundstück-Kacheln sollten zunächst zu einem Widget zusammengelegt werden.
Das hätte Konfigurationsschalter gebraucht und damit genau den Fehler
wiederholt, der an anderer Stelle gerade entfernt wurde. Geteilt wird deshalb nur
der Rahmen. Die gemeinsame Lade-Logik wurde unter anderem in `auth_gate.dart` eingeführt.
`chat_page.dart` behielt wegen seines Polling- und Cursor-Verhaltens die eigene
Zustandsverwaltung.

Ein Fehler entstand erst durch die Überarbeitung: Beim Umbau der Navigation
wurden die Beschriftungen versehentlich ohne Umlaute geschrieben. Elf
Widget-Tests schlugen daraufhin fehl. Nach der Korrektur liefen wieder alle
61 Tests durch.

**Übernommen, verändert oder verworfen:** Übernommen wurden alle acht
Befunde als Analyse. Umgesetzt wurden sie bis auf `chat_page.dart`, das mit 21
Verschachtelungsebenen am komplexesten ist und dessen Polling-, Cursor- und
Scroll-Verhalten kein Test vollständig abdeckt. Ein Umbau ohne belastbare
Testabdeckung wäre nicht verantwortbar gewesen. Die Messwerte danach: Verschachtelung
in `home_page.dart` von 25 auf 14, `build` von 262 auf 49 Zeilen, `item_store.dart`
von 242 auf 162 Zeilen.

**Bewertung:** Dieser Abschnitt zeigt einen anderen Einsatzzweck als die übrigen.
Hier hat die KI nicht Funktionen erzeugt, sondern vorhandenen Code gemessen und
benannt und mit überprüfbaren Belegstellen versehen. Das ist der Einsatz, der sich
am ehesten lohnt, weil das Ergebnis gegen die bestehende Testsuite gehalten
werden kann. Gleichzeitig zeigt der eingebaute Umlaut-Fehler, dass auch eine rein
strukturelle Änderung Verhalten verändern kann und ohne Tests nicht abzunehmen
ist. Dass die Tests ihn innerhalb von Sekunden gefunden haben, ist der
eigentliche Nutzen der vorher investierten Testarbeit.

**Eigener Beitrag und Verantwortung:** Die Umsetzung dieser acht Punkte stammt
von der KI, nicht von mir. Mein Beitrag besteht darin, die Prüfung beauftragt,
die Befunde geprüft und die Änderungen gegen meine eigene Testsuite abgenommen
zu haben. Ich stehe dafür ein, die eingeführten Bausteine
(`LoadingState`, `ItemCard`, `RetryMessage`, `database_schema.dart`, die
Reiter-Liste der Navigation) erklären zu können.

## Gesamtreflexion

Die Gesamtreflexion betrachtet Nutzen, Grenzen und Konsequenzen des KI-Einsatzes.
Die fünf Leitfragen stammen aus den Modulunterlagen.

### Welche Tätigkeiten würde ich künftig bevorzugt an KI delegieren?

Das Aufsetzen einer Grundstruktur hat am deutlichsten Zeit gespart: Projektgerüst,
Startskripte, erste Tabellen, ein lauffähiger Ausgangspunkt. Ebenso brauchbar
waren erste Testgerüste, Erläuterungen zu Fehlermeldungen und eine Struktur für
die Dokumentation. Dazugekommen ist am Schluss ein Einsatzzweck, den ich vorher
nicht auf dem Schirm hatte: vorhandenen Code gegen Clean-Code-Regeln prüfen zu
lassen (Beispiel 3). Das liefert Belegstellen und Messwerte statt eines Gefühls
und lässt sich gegen die Testsuite abnehmen.

### Welche Tätigkeiten würde ich bewusst selbst durchführen?

Anforderungen, fachliche Rollen und das Datenmodell. Die Rückmeldungen zur
Fotoauswahl, zu den Erstellerrechten und zur Archivierung zeigen, dass ich die
Nutzungssituation im Verein besser beurteilen konnte als ein allgemeiner
Vorschlag. Dazu gehört auch die Abnahme: zu entscheiden, wann etwas fertig ist,
und das an einem echten Ablauf zu prüfen statt an einem grünen Testlauf.

### Welche Fehler hätte ich ohne eigene Fachkenntnisse oder Tests möglicherweise nicht entdeckt?

Vier konkrete:

1. **Die Fotoauswahl** (Beispiel 2). Oberfläche und Mock-Tests wirkten fertig,
   das Dateiauswahl-Plugin war im laufenden Frontend aber nicht registriert.
   Gefunden nur durch einen manuellen Versuch im Browser.
2. **Die fehlende Übergabebestätigung** (siehe Überblick zum KI-Einsatz). Das Archiv war
   vorhanden, ein Must-Kriterium aus meinem eigenen Proposal aber unerfüllt.
   Gefunden nur durch den Abgleich mit der Kriterienmatrix.
3. **Die asynchrone Lücke im Chat** (siehe Überblick zum KI-Einsatz). Eine verspätete
   Sendebestätigung konnte Nachrichten in einen bereits gelöschten Chat
   zurückschreiben.
4. **Zu eng gefasste Rechte** (siehe Überblick zum KI-Einsatz). Die Entscheidung über
   Ansprüche war zunächst auf Admins beschränkt. Im Verein muss auch die
   einstellende Person entscheiden dürfen. Hätten die generierten Tests diese
   Annahme festgeschrieben, wäre der Fehler dauerhaft grün gewesen.

Der vierte Punkt ist der unangenehmste: Ein Test, der die falsche Annahme prüft,
verdeckt den Fehler, statt ihn zu zeigen.

### Wie hat sich meine Art verändert, Aufgaben zu formulieren und Ergebnisse zu prüfen?

Am Anfang standen offene Aufträge wie „richte das Projekt ein“. Im Original waren
sie noch deutlich knapper formuliert als in den oben wiedergegebenen Fassungen. Was dabei
herauskam, war brauchbar, aber ich konnte nicht beurteilen, ob es stimmte.
Beim Backend-Port etwa lief der Prozess nicht unter der Adresse, die genannt
wurde. Später habe ich Anforderungen enger gefasst und vor allem Gegenbeispiele
mitgegeben: nicht nur „Ansprüche sollen funktionieren“, sondern auch „ein
Unbeteiligter darf den Chat nicht lesen, auch nicht über eine geratene ID“.

Beim Prüfen hat sich die Reihenfolge umgedreht. Zuerst habe ich gelesen, ob der
Code plausibel aussieht. Inzwischen prüfe ich zuerst, ob es einen Test gibt, der
bei falschem Verhalten auch wirklich fehlschlägt. Dass beim Refactoring
elf Tests sofort rot wurden (Beispiel 3), hat diese Reihenfolge
bestätigt.

### Was ist meine wichtigste Erkenntnis für zukünftige Softwareprojekte?

Plausibel aussehender Code und nachgewiesenes Verhalten sind zwei verschiedene
Dinge, und KI verkleinert diesen Abstand nicht. Sie vergrößert ihn eher, weil
das Ergebnis fertiger wirkt, als es ist. Was den Abstand verkleinert, ist eine
Testsuite, die auch das Verbotene prüft, und eine Kriterienmatrix, die man von
Anfang an führt.

Ich habe zunächst lokal gearbeitet und erst den fertigen Stand in einem
Abschluss-Commit festgehalten. Die Versionshistorie zeigt deshalb den Endstand,
aber nicht die einzelnen Entwicklungsschritte. Das erschwert es, eigene
Änderungen und die Überarbeitung von KI-Vorschlägen im Nachhinein nachzuvollziehen.
Lokal zu arbeiten hätte regelmäßige Git-Commits nicht ausgeschlossen.

Beim nächsten Projekt würde ich Git von Anfang an verwenden und nach kleinen,
fachlich zusammengehörigen Änderungen aussagekräftige Commits erstellen.
Größere KI-Vorschläge würde ich einzeln prüfen, überarbeiten und anschließend
festhalten. So ließen sich Änderungen vergleichen und bei Bedarf zurücknehmen.
Das Journal würde ich parallel zur Entwicklung führen. Eine Versionshistorie
allein weist zwar keine Urheberschaft nach, zusammen mit dem Journal macht sie
Entscheidungen und Nacharbeit aber besser nachvollziehbar. Für dieses Projekt
nenne ich keine Prozentangabe zum Eigenanteil, weil die Grundlage dafür nicht
systematisch erfasst wurde.

KI-Unterstützung spart Entwicklungszeit. Die Verantwortung für Richtigkeit,
Nachvollziehbarkeit und die ehrliche Darstellung des eigenen Beitrags bleibt
davon unberührt.

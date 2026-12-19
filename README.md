# Basil

Basil (Xcode-Projekt und Target intern `Basal`) ist eine native iOS-App zur lokalen Analyse von CamAPS-Textdateien. Sie importiert eine CamAPS-`.txt`-Datei, zeigt das stündliche Profil der Insulin-Infusion (Median mit 25–75-%-Band; bei einem Trimming-Anteil unter 50 % wahlweise der getrimmte Mittelwert) als Diagramm und Stundenliste. Zeitraum und Trimming-Anteil (Standard 50 %) lassen sich in den Optionen ändern. Über „Teilen“ gibt es die Auswertung als PDF-Bericht (eine A4-Seite) oder die Stundenwerte als CSV.

Die App ergänzt keine medizinische Interpretation. Sie berechnet und visualisiert nur die stündliche Zusammenfassung.

## Voraussetzungen

- macOS mit Xcode 26.5 oder neuer
- iOS-26-Simulator, zum Beispiel `iPhone 17 Pro`
- XcodeGen 2.42 oder neuer

## Lokal entwickeln

Das Xcode-Projekt wird nicht eingecheckt, sondern mit XcodeGen aus `project.yml` erzeugt.
Die Team-ID steht nicht im Repo, sondern in einer lokalen Datei:

```sh
brew install xcodegen
echo "DEVELOPMENT_TEAM = <TEAMID>" > Config/BasilConfig.local.xcconfig
xcodegen generate
xcodebuild test -scheme Basal -destination 'platform=iOS Simulator,name=iPhone 17 Pro'
open Basal.xcodeproj
```

Die Bundle-ID ergibt sich daraus als `com.<TEAMID>.Basil`.

## Tests

Die Unit-Tests für Parser und Analyse laufen mit synthetischen Daten. Zwei Tests nutzen
zusätzlich einen echten CamAPS-Export. Echte Therapiedaten werden nicht eingecheckt: Wer die
Tests lokal vollständig laufen lassen will, legt einen Export als
`BasalTests/Fixtures/camaps_fixture.txt` ab (per `.gitignore` ausgeschlossen). Die Tests lesen
sie im Simulator direkt aus dem Quellordner. Fehlt die Datei, werden diese Tests übersprungen.
Ein Referenztest vergleicht die Berechnung mit fest hinterlegten Werten einer synthetischen Datei
(`BasalTests/Reference`, Details in `docs/algorithm.md`). Die Tests nutzen Swift Testing.

## Build über GitHub Actions (TestFlight)

Aufbau wie bei DiabTimer. Die Secrets `TEAMID`, `FASTLANE_KEY_ID`, `FASTLANE_ISSUER_ID`,
`FASTLANE_KEY`, `GH_PAT` und `MATCH_PASSWORD` kommen aus den Organisations-Secrets. Signiert
wird mit dem bestehenden Repo `Match-Secrets` (fastlane match).

Einmalige Einrichtung:

1. Prüfen, dass die Organisations-Secrets für dieses Repo freigegeben sind
   (Organisation › Settings › Secrets and variables › Actions).
2. Workflow **1. Validate Secrets** ausführen.
3. Workflow **2. Add Identifiers** ausführen. Legt `com.<TEAMID>.Basil` an.
4. In [App Store Connect](https://appstoreconnect.apple.com) die App „Basil“ mit der
   Bundle-ID `com.<TEAMID>.Basil` anlegen und eine interne Testgruppe einrichten.
5. Workflow **3. Create Certificates** ausführen.
6. Workflow **4. Build Basil** ausführen.

Danach baut **4. Build Basil Auto** jeden Sonntag, wenn es neue Commits auf `main` gibt, und am
2. Sonntag im Monat in jedem Fall. Abschalten über die Repo-Variablen
`BUILD_ON_NEW_COMMITS=false` bzw. `SCHEDULED_BUILD=false`.

Das gemeinsame Verteilungszertifikat wird hier nie widerrufen. Läuft es ab, wird es zentral im
Loop-Fork erneuert, danach hier Workflow 3 erneut ausführen.

Die Versionsnummer steht in `Config/VersionOverride.xcconfig`, die Build-Nummer setzt die CI.

## Bedienung

1. App starten. Beim ersten Start erscheint einmalig ein Hinweis, dass die App keine Therapieempfehlung gibt, der mit `Verstanden` bestätigt wird.
2. `CamAPS-Datei importieren` wählen und eine CamAPS-Textdatei auswählen. Alternativ die Datei in Dateien oder Mail über `Teilen` bzw. `Öffnen in` an Basil übergeben.
3. Zeitraum und Trimming-Anteil einstellen. Die Auswertung rechnet bei jeder Änderung sofort neu.

Die App zeigt zwei Diagramme und eine Tabelle:

- Mittelwert und getrimmter Mittelwert je Stunde
- Median mit 25/75-Perzentil je Stunde
- tabellarische Werte inklusive Gesamtzeile

## Datenschutz

Alle Daten werden lokal auf dem Gerät verarbeitet. Die App lädt keine Dateien auf einen Server hoch und enthält kein Backend. Importierte Dateien werden für die aktuelle Analyse gelesen; es wird keine Analysehistorie gespeichert.

## Struktur

- `Basal/Services/CamAPSParser.swift`: liest den `Insulin_infusion`-Abschnitt aus CamAPS-Dateien.
- `Basal/Services/BasalAnalysisService.swift`: berechnet die stündliche Zusammenfassung.
- `Basal/Views`: SwiftUI-Oberfläche mit Import, Einstellungen, Diagrammen und Tabelle.
- `BasalTests`: Unit-Tests für Parser und Analyse.
- `docs/algorithm.md`: fachliche Beschreibung der Berechnung.
- `docs/project-structure.md`: technische Orientierung im Projekt.

## Lizenz

GPL-3.0, siehe [LICENSE](LICENSE).

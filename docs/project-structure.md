# Projektstruktur

Basil (intern `Basal`) ist ein XcodeGen-Projekt. Die Datei `project.yml` ist die Quelle für das Xcode-Projekt; `Basal.xcodeproj` wird daraus erzeugt und nicht eingecheckt. Bundle-ID und Version kommen aus `Config/*.xcconfig`, Signing und Upload aus `fastlane/` und `.github/workflows/`.

```text
Basal/
  App/
    BasalApp.swift
  Models/
    AnalysisModels.swift
  Services/
    CamAPSParser.swift
    BasalAnalysisService.swift
  ViewModels/
    AnalysisViewModel.swift
  Views/
    ContentView.swift
    EmptyStateView.swift
    AnalysisView.swift
    BasalProfileChart.swift
    HourRow.swift
    HourDetailView.swift
    OptionsView.swift
    InfoView.swift
    SummaryCSV.swift
    Formatting.swift
  Report/
    AnalysisReport.swift
    AnalysisReportView.swift
    AnalysisReportPDF.swift
  Resources/
    Info.plist (von XcodeGen erzeugt)
    Assets.xcassets
BasalTests/
docs/
project.yml
```

## Verantwortlichkeiten

`CamAPSParser` kennt das CamAPS-Textformat und gibt eine sortierte Liste von `InfusionEvent` zurück.

`BasalAnalysisService` kennt die fachliche Berechnung. Er erzeugt aus Events, Datumsbereich und Trimming ein `BasalAnalysisResult`.

`AnalysisViewModel` verbindet Import, Parser, Analyse-Service und SwiftUI. Es hält den UI-Zustand, enthält aber keine eigene Statistiklogik.

Die Views sind reine Darstellung:

- `ContentView`: Navigation, Dateiimport, Sheets
- `EmptyStateView`: erster Start ohne Datei
- `AnalysisView`: Hauptscreen mit Zeitraum, Kennzahl (bei 50 % Trimming nur Median, sonst Median oder getrimmt), Tagesprofil und Stundenliste
- `BasalProfileChart`: Stufenlinie mit 25–75-%-Band, Stunde per Wischen wählbar
- `HourRow`, `HourDetailView`: Stunde in der Liste und Sheet mit allen Kennzahlen und Tageswerten
- `OptionsView`: Zeitraum (Schnellwahl und Von/Bis), Trimming, Datei, Hinweis
- `SummaryCSV`: Stundenwerte als CSV zum Teilen
- `AnalysisReport`, `AnalysisReportView`, `AnalysisReportPDF`: PDF-Bericht (eine A4-Seite mit Tagessummen, Tagesprofil und Stundentabelle), wird erst beim Teilen lokal erzeugt

Die zuletzt geöffnete Datei wird nur lokal in Application Support gespeichert, damit Basil beim nächsten Start direkt die Auswertung zeigt.

## Tests

Die Tests verwenden kleine synthetische Datensätze und, falls lokal vorhanden, einen echten CamAPS-Export unter `BasalTests/Fixtures/camaps_fixture.txt` (nicht im Repo).

Die wichtigsten Fälle:

- CamAPS-Block wird korrekt gefunden.
- Fehlende Abschnitte liefern verständliche Fehler.
- Segmente werden an Stunden und Mitternacht geteilt.
- Datumsbereiche sind inklusiv.
- Trimming und Perzentile bleiben stabil.
- Die Beispieldatei erzeugt alle 24 Stunden.
- Der PDF-Bericht ist eine A4-Seite und enthält Zeitraum, Kennzahlen und Tabelle als Text.

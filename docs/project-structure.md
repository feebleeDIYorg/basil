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
    ImportPanel.swift
    AnalysisControls.swift
    AnalysisCharts.swift
    SummaryTable.swift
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

- `ImportPanel`: Dateiauswahl
- `AnalysisControls`: Zeitraum, Trimming und Aktualisieren
- `AnalysisCharts`: Swift-Charts-Visualisierung
- `SummaryTable`: tabellarische Zusammenfassung

## Tests

Die Tests verwenden kleine synthetische Datensätze und, falls lokal vorhanden, einen echten CamAPS-Export unter `BasalTests/Fixtures/camaps_fixture.txt` (nicht im Repo).

Die wichtigsten Fälle:

- CamAPS-Block wird korrekt gefunden.
- Fehlende Abschnitte liefern verständliche Fehler.
- Segmente werden an Stunden und Mitternacht geteilt.
- Datumsbereiche sind inklusiv.
- Trimming und Perzentile bleiben stabil.
- Die Beispieldatei erzeugt alle 24 Stunden.

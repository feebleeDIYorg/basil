import SwiftUI

/// Einstellungen der Auswertung als Sheet: Zeitraum, Trimming, Datei, Info.
struct OptionsView: View {
    @Bindable var viewModel: AnalysisViewModel
    /// Wird nach dem Schließen ausgeführt, damit der Dateidialog nicht mit dem Sheet kollidiert.
    let onImportRequested: () -> Void

    @Environment(\.dismiss) private var dismiss

    private var presetBinding: Binding<DateRangePreset?> {
        Binding(
            get: { viewModel.activePreset },
            set: { if let preset = $0 { viewModel.apply(preset) } }
        )
    }

    private var trimmingPercent: Binding<Int> {
        Binding(
            get: { Int((viewModel.trimming * 100).rounded()) },
            set: { viewModel.trimming = Double($0) / 100 }
        )
    }

    var body: some View {
        NavigationStack {
            Form {
                if let range = viewModel.availableDateRange {
                    Section {
                        Picker("Schnellwahl", selection: presetBinding) {
                            ForEach(DateRangePreset.allCases) { preset in
                                Text(preset.title).tag(Optional(preset))
                            }
                        }
                        .pickerStyle(.segmented)
                        .listRowBackground(Color.clear)
                        .listRowInsets(EdgeInsets())

                        // "Von" kann nicht hinter "Bis" liegen und umgekehrt.
                        DatePicker("Von", selection: $viewModel.startDate, in: range.lowerBound ... max(range.lowerBound, viewModel.endDate), displayedComponents: .date)
                        DatePicker("Bis", selection: $viewModel.endDate, in: min(viewModel.startDate, range.upperBound) ... range.upperBound, displayedComponents: .date)
                    } header: {
                        Text("Zeitraum")
                    } footer: {
                        Text("In der Datei: \(range.lowerBound.fullGermanDate) – \(range.upperBound.fullGermanDate)")
                    }
                }

                Section {
                    Stepper(value: trimmingPercent, in: 0 ... 50, step: 5) {
                        LabeledContent("Trimmen", value: viewModel.trimmingPercentLabel)
                            .monospacedDigit()
                    }
                } header: {
                    Text("Ausreißer")
                } footer: {
                    Text("Für den getrimmten Mittelwert fallen je Stunde die höchsten und niedrigsten \(viewModel.trimmingPercentLabel) der Tage weg. 50 % entspricht dem Median, dann zeigt Basil nur den Median. Bei anderen Werten lässt sich auf dem Hauptscreen zusätzlich der getrimmte Mittelwert wählen.")
                }

                Section("Datei") {
                    if let fileName = viewModel.importedFileName {
                        LabeledContent {
                            if let importDate = viewModel.importDate {
                                Text(importDate.formatted(.relative(presentation: .named)))
                            }
                        } label: {
                            Label(fileName, systemImage: "doc.text")
                                .lineLimit(1)
                        }
                    }
                    Button("Andere Datei öffnen …") {
                        dismiss()
                        onImportRequested()
                    }
                }

                Section {
                    NavigationLink("Hinweis & Methodik") {
                        InfoView()
                    }
                }
            }
            .navigationTitle("Auswertung")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    // Änderungen gelten sofort, deshalb nur Schließen statt Sichern/Abbrechen.
                    Button(role: .close) { dismiss() }
                }
            }
        }
        .presentationDetents([.large])
    }
}

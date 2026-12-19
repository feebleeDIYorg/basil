import SwiftUI

/// Hauptscreen: Zeitraum, Kennzahl, Tagesprofil und Stundenliste.
struct AnalysisView: View {
    let viewModel: AnalysisViewModel
    @Binding var statistic: SummaryStatistic
    let onShowOptions: () -> Void

    @State private var selectedHour: Int?
    @State private var detailSummary: HourlySummary?
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    private var statisticTitle: String {
        statistic.title(trimmingLabel: viewModel.trimmingPercentLabel)
    }

    private var comparisonTitle: String {
        statistic.comparison.title(trimmingLabel: viewModel.trimmingPercentLabel)
    }

    private var rangeLabel: String {
        let days = viewModel.selectedDayCount
        return "\(viewModel.startDate.shortGermanDate) – \(viewModel.endDate.shortGermanDate) · \(days) \(days == 1 ? "Tag" : "Tage")"
    }

    var body: some View {
        Group {
            if isWide, let result = viewModel.result {
                // iPad und Querformat: Diagramm links, Stundenliste rechts.
                HStack(spacing: 0) {
                    list {
                        profileSections(result)
                    }
                    list {
                        hoursSection(result)
                    }
                    .frame(maxWidth: 440)
                }
            } else {
                list {
                    if let result = viewModel.result {
                        profileSections(result)
                        hoursSection(result)
                    }
                }
            }
        }
        // Zeitraum und Kennzahl bleiben beim Scrollen oben stehen, die Liste läuft unter
        // dem Glas-Rand durch.
        .safeAreaBar(edge: .top) {
            rangeAndStatisticBar
        }
        .toolbar {
            if let result = viewModel.result {
                ToolbarItem(placement: .bottomBar) {
                    shareMenu(result)
                }
            }
        }
        .sheet(item: $detailSummary) { summary in
            HourDetailView(summary: summary, statistic: statistic, trimmingLabel: viewModel.trimmingPercentLabel)
        }
        .onChange(of: viewModel.result) { _, _ in
            selectedHour = nil
        }
    }

    private var isWide: Bool {
        horizontalSizeClass == .regular
    }

    private func list<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        List {
            content()
        }
        .listStyle(.insetGrouped)
        .contentMargins(.top, 4, for: .scrollContent)
    }

    @ViewBuilder
    private func profileSections(_ result: BasalAnalysisResult) -> some View {
        Section {
            profileCard(result)
        }

        if !result.gaps.isEmpty {
            Section {
                DataGapNotice(gaps: result.gaps)
            }
        }
    }

    private func hoursSection(_ result: BasalAnalysisResult) -> some View {
        Section {
            let scale = result.summaries.map(\.q75).max() ?? 0
            ForEach(result.summaries) { summary in
                Button {
                    detailSummary = summary
                } label: {
                    HourRow(
                        summary: summary,
                        value: statistic.value(of: summary),
                        scaleMaximum: scale
                    )
                }
                .buttonStyle(.plain)
                .listRowBackground(summary.hour == selectedHour ? Color.accentColor.opacity(0.12) : nil)
            }

            LabeledContent("Summe") {
                Text("\(statistic.value(of: result.total).dailyTotalNumber) IE/Tag")
                    .fontWeight(.semibold)
                    .foregroundStyle(.primary)
                    .monospacedDigit()
            }
        } header: {
            HStack(alignment: .firstTextBaseline) {
                Text("Stunden")
                Spacer()
                Text("IE/h")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        } footer: {
            Text("Balken: Bereich vom 25. bis 75. Perzentil, Strich: \(statisticTitle). Im Diagramm zeigt die gestrichelte orange Linie zum Vergleich den \(comparisonTitle). Tippe auf eine Stunde für alle Kennzahlen.")
        }
        .headerProminence(.increased)
    }

    private var rangeAndStatisticBar: some View {
        VStack(spacing: 8) {
            Button(action: onShowOptions) {
                Label(rangeLabel, systemImage: "calendar")
                    .font(.subheadline.weight(.medium))
            }
            .buttonStyle(.glass)
            .accessibilityHint("Zeitraum und Trimming ändern")

            let choices = SummaryStatistic.selectable(trimming: viewModel.trimming)
            if choices.count > 1 {
                Picker("Kennzahl", selection: $statistic) {
                    ForEach(choices) { statistic in
                        Text(statistic.title(trimmingLabel: viewModel.trimmingPercentLabel)).tag(statistic)
                    }
                }
                .pickerStyle(.segmented)
                .frame(maxWidth: 520)
            }
        }
        .padding(.horizontal)
        .padding(.bottom, 8)
    }

    /// Teilen als PDF-Bericht (Zusammenfassung, Diagramm, Tabelle) oder als CSV-Tabelle.
    private func shareMenu(_ result: BasalAnalysisResult) -> some View {
        let report = AnalysisReport(viewModel: viewModel, result: result, statistic: statistic)
        return Menu {
            ShareLink(
                item: AnalysisReportPDF(report: report),
                preview: SharePreview(report.fileName)
            ) {
                Label("PDF-Bericht", systemImage: "doc.richtext")
            }
            let csv = SummaryCSV(result: result, trimmingLabel: viewModel.trimmingPercentLabel, createdAt: report.createdAt)
            ShareLink(item: csv, preview: SharePreview(csv.fileName)) {
                Label("CSV-Tabelle", systemImage: "tablecells")
            }
        } label: {
            Label("Teilen", systemImage: "square.and.arrow.up")
        }
    }

    private func profileCard(_ result: BasalAnalysisResult) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .bottom) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Basal pro Tag")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .textCase(.uppercase)
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text(statistic.value(of: result.total).dailyTotalNumber)
                            .font(.largeTitle.bold())
                            .monospacedDigit()
                            .contentTransition(.numericText())
                        Text("IE")
                            .font(.headline)
                            .foregroundStyle(.secondary)
                    }
                    Text("\(comparisonTitle) \(statistic.comparison.value(of: result.total).dailyTotalNumber) IE")
                        .font(.caption)
                        .foregroundStyle(comparisonLineColor)
                        .monospacedDigit()
                }
                .accessibilityElement(children: .combine)

                Spacer()

                selectionInfo(result)
            }

            BasalProfileChart(
                summaries: result.summaries,
                statistic: statistic,
                statisticTitle: statisticTitle,
                selectedHour: $selectedHour,
                height: isWide ? 300 : 200
            )

            BasalProfileLegend(statisticTitle: statisticTitle, comparisonTitle: comparisonTitle)
        }
        .padding(.vertical, 6)
        .animation(.default, value: statistic)
    }

    @ViewBuilder
    private func selectionInfo(_ result: BasalAnalysisResult) -> some View {
        if let selectedHour, let summary = result.summaries.first(where: { $0.hour == selectedHour }) {
            VStack(alignment: .trailing, spacing: 2) {
                Text(summary.hourRangeLabel)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                Text("\(statisticTitle): \(statistic.value(of: summary).basalNumber) IE/h")
                    .font(.headline)
                    .foregroundStyle(Color.accentColor)
                    .monospacedDigit()
                Text("25–75 %: \(summary.q25.basalNumber)–\(summary.q75.basalNumber)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
                Text("\(comparisonTitle): \(statistic.comparison.value(of: summary).basalNumber)")
                    .font(.caption)
                    .foregroundStyle(comparisonLineColor)
                    .monospacedDigit()
            }
            .accessibilityElement(children: .combine)
        } else {
            Text("Zum Ablesen übers\nDiagramm ziehen")
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.trailing)
        }
    }
}

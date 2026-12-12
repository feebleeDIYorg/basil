import SwiftUI

/// Eine A4-Seite des PDF-Berichts: Kopf, Tagessummen, Tagesprofil und Stundentabelle.
/// Feste Schriftgrößen in Punkt und immer helles Erscheinungsbild, damit der Bericht
/// unabhängig von Dark Mode und Textgröße gleich aussieht und gedruckt werden kann.
struct AnalysisReportView: View {
    let report: AnalysisReport

    static let pageWidth: CGFloat = 595.2
    static let pageHeight: CGFloat = 841.8
    static let margin: CGFloat = 40

    private let accent = Color("AccentColor")

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            header
            totals
            profile
            table
            Spacer(minLength: 0)
            footer
        }
        .padding(Self.margin)
        .frame(width: Self.pageWidth, alignment: .topLeading)
        .frame(minHeight: Self.pageHeight, alignment: .top)
        .background(Color.white)
        .foregroundStyle(Color.black)
        .tint(accent)
        .environment(\.colorScheme, .light)
        .dynamicTypeSize(.large)
    }

    // MARK: - Kopf

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline) {
                Text("Basalraten-Auswertung")
                    .font(.system(size: 20, weight: .bold))
                Spacer()
                Text("Basil")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(accent)
            }
            Text(report.rangeLabel)
                .font(.system(size: 12, weight: .medium))

            VStack(alignment: .leading, spacing: 2) {
                metaRow("Datei", report.sourceFileName ?? "–")
                metaRow("Kennzahl", report.statisticTitle)
                metaRow("Erstellt", report.createdLabel)
            }
            .font(.system(size: 9))
            .padding(.top, 2)

            Divider().overlay(Color.black.opacity(0.2))
        }
    }

    private func metaRow(_ label: String, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text(label)
                .foregroundStyle(Color.black.opacity(0.55))
                .frame(width: 48, alignment: .leading)
            Text(value)
                .lineLimit(1)
                .truncationMode(.middle)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    // MARK: - Tagessummen

    private var totals: some View {
        VStack(alignment: .leading, spacing: 6) {
            sectionTitle("Basal pro Tag")
            HStack(spacing: 10) {
                ForEach(SummaryStatistic.selectable(trimming: report.trimming)) { statistic in
                    totalTile(statistic)
                }
            }
        }
    }

    private func totalTile(_ statistic: SummaryStatistic) -> some View {
        let isSelected = statistic == report.statistic
        return VStack(alignment: .leading, spacing: 2) {
            Text(statistic.title(trimmingLabel: report.trimmingLabel))
                .font(.system(size: 9, weight: isSelected ? .semibold : .regular))
                .foregroundStyle(isSelected ? accent : Color.black.opacity(0.6))
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(statistic.value(of: report.result.total).dailyTotalNumber)
                    .font(.system(size: 18, weight: isSelected ? .bold : .medium))
                    .monospacedDigit()
                Text("IE")
                    .font(.system(size: 10))
                    .foregroundStyle(Color.black.opacity(0.6))
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 6)
                .fill(isSelected ? accent.opacity(0.10) : Color.black.opacity(0.04))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 6)
                .stroke(isSelected ? accent.opacity(0.6) : Color.clear, lineWidth: 1)
        )
    }

    // MARK: - Tagesprofil

    private var profile: some View {
        VStack(alignment: .leading, spacing: 6) {
            sectionTitle("Tagesprofil (IE/h)")
            BasalProfileChart(
                summaries: report.result.summaries,
                statistic: report.statistic,
                statisticTitle: report.statisticTitle,
                selectedHour: .constant(nil),
                height: 130
            )
            .font(.system(size: 8))
            BasalProfileLegend(
                statisticTitle: report.statisticTitle,
                comparisonTitle: report.statistic.comparison.title(trimmingLabel: report.trimmingLabel)
            )
                .font(.system(size: 8))
        }
    }

    // MARK: - Stundentabelle

    private enum Column: CaseIterable {
        case hour, median, q25, q75, mean, trimmed, minimum, maximum, days

        var statistic: SummaryStatistic? {
            switch self {
            case .median: .median
            case .mean: .mean
            case .trimmed: .trimmedMean
            default: nil
            }
        }
    }

    private func title(of column: Column) -> String {
        switch column {
        case .hour: "Stunde"
        case .median: "Median"
        case .q25: "25 %"
        case .q75: "75 %"
        case .mean: "Mittel"
        case .trimmed: "Getr. \(report.trimmingLabel)"
        case .minimum: "Min"
        case .maximum: "Max"
        case .days: "Tage"
        }
    }

    private func value(of column: Column, for summary: HourlySummary) -> String {
        switch column {
        case .hour: summary.hourRangeLabel
        case .median: summary.median.basalNumber
        case .q25: summary.q25.basalNumber
        case .q75: summary.q75.basalNumber
        case .mean: summary.mean.basalNumber
        case .trimmed: summary.trimmedMean.basalNumber
        case .minimum: summary.minimum.basalNumber
        case .maximum: summary.maximum.basalNumber
        case .days: String(summary.dailyValues.count)
        }
    }

    private func totalValue(of column: Column) -> String {
        switch column {
        case .hour: "Summe/Tag"
        case .median: report.result.total.median.dailyTotalNumber
        case .mean: report.result.total.mean.dailyTotalNumber
        case .trimmed: report.result.total.trimmedMean.dailyTotalNumber
        default: ""
        }
    }

    private var table: some View {
        VStack(alignment: .leading, spacing: 6) {
            sectionTitle("Stundenwerte (IE/h)")
            Grid(horizontalSpacing: 0, verticalSpacing: 0) {
                GridRow {
                    ForEach(Column.allCases, id: \.self) { column in
                        cell(title(of: column), column: column, weight: .semibold)
                    }
                }
                .foregroundStyle(Color.black.opacity(0.65))
                Divider().overlay(Color.black.opacity(0.3)).gridCellUnsizedAxes(.horizontal)

                ForEach(report.result.summaries) { summary in
                    GridRow {
                        ForEach(Column.allCases, id: \.self) { column in
                            cell(value(of: column, for: summary), column: column)
                        }
                    }
                    .background(summary.hour.isMultiple(of: 2) ? Color.clear : Color.black.opacity(0.03))
                }

                Divider().overlay(Color.black.opacity(0.3)).gridCellUnsizedAxes(.horizontal)
                GridRow {
                    ForEach(Column.allCases, id: \.self) { column in
                        cell(totalValue(of: column), column: column, weight: .semibold)
                    }
                }
            }
            .font(.system(size: 8))
            .monospacedDigit()
        }
    }

    private func cell(_ text: String, column: Column, weight: Font.Weight = .regular) -> some View {
        let isSelected = column.statistic == report.statistic
        return Text(text)
            .fontWeight(isSelected ? .semibold : weight)
            .foregroundStyle(isSelected ? AnyShapeStyle(accent) : AnyShapeStyle(.foreground))
            .lineLimit(1)
            .padding(.vertical, 1.5)
            .padding(.horizontal, 4)
            .frame(
                minWidth: column == .hour ? 66 : nil,
                maxWidth: .infinity,
                alignment: column == .hour ? .leading : .trailing
            )
            .background(isSelected ? accent.opacity(0.08) : Color.clear)
    }

    // MARK: - Fuß

    private var footer: some View {
        Text("Erstellt mit Basil \(report.appVersion) aus CamAPS-Daten. Band im Diagramm: 25. bis 75. Perzentil der Tage.")
            .font(.system(size: 7.5))
            .foregroundStyle(Color.black.opacity(0.5))
    }

    private func sectionTitle(_ text: String) -> some View {
        Text(text.uppercased())
            .font(.system(size: 9, weight: .semibold))
            .foregroundStyle(Color.black.opacity(0.55))
    }
}

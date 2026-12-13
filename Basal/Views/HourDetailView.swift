import Charts
import SwiftUI

/// Sheet für eine Stunde: alle Kennzahlen und der Wert jedes einzelnen Tages.
struct HourDetailView: View {
    let summary: HourlySummary
    let statistic: SummaryStatistic
    let trimmingLabel: String

    @Environment(\.dismiss) private var dismiss

    private var statisticValue: Double { statistic.value(of: summary) }
    private var comparisonTitle: String { statistic.comparison.title(trimmingLabel: trimmingLabel) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 3), spacing: 8) {
                        StatTile(title: "Median", value: summary.median.basalNumber)
                        StatTile(title: "Getrimmt \(trimmingLabel)", value: summary.trimmedMean.basalNumber)
                        StatTile(title: "Mittelwert", value: summary.mean.basalNumber)
                        StatTile(title: "25 %", value: summary.q25.basalNumber)
                        StatTile(title: "75 %", value: summary.q75.basalNumber)
                        StatTile(title: "Min – Max", value: "\(summary.minimum.basalNumber)–\(summary.maximum.basalNumber)")
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        Text("Jeder Tag um \(summary.hourLabel) Uhr")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.secondary)
                        dailyChart
                        Text("\(summary.dailyValues.count) Tage · Linie: \(statistic.title(trimmingLabel: trimmingLabel)), gestrichelt: \(comparisonTitle), Band: 25–75 %")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .padding()
                    .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14))
                }
                .padding()
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle(summary.hourRangeLabel)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fertig") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private var dailyChart: some View {
        Chart {
            if let first = summary.dailyValues.first?.day, let last = summary.dailyValues.last?.day {
                RectangleMark(
                    xStart: .value("Tag", first),
                    xEnd: .value("Tag", last),
                    yStart: .value("25 %", summary.q25),
                    yEnd: .value("75 %", summary.q75)
                )
                .foregroundStyle(Color.accentColor.opacity(0.18))
            }

            RuleMark(y: .value(statistic.title(trimmingLabel: trimmingLabel), statisticValue))
                .foregroundStyle(Color.accentColor)
                .lineStyle(StrokeStyle(lineWidth: 1.5))

            RuleMark(y: .value(comparisonTitle, statistic.comparison.value(of: summary)))
                .foregroundStyle(comparisonLineColor)
                .lineStyle(StrokeStyle(lineWidth: 1.5, dash: [4, 3]))

            ForEach(summary.dailyValues) { day in
                PointMark(
                    x: .value("Tag", day.day),
                    y: .value("IE", day.units)
                )
                .foregroundStyle(Color.accentColor)
                .symbolSize(30)
            }
        }
        .chartXAxis {
            AxisMarks(values: .automatic(desiredCount: 4)) { _ in
                AxisGridLine()
                AxisValueLabel(format: .dateTime.day().month(.abbreviated))
            }
        }
        .chartYAxis {
            AxisMarks(position: .leading)
        }
        .frame(height: 160)
        .accessibilityLabel("Infundierte Einheiten um \(summary.hourLabel) Uhr an jedem Tag")
    }
}

private struct StatTile: View {
    let title: String
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Text(value)
                .font(.headline)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12))
        .accessibilityElement(children: .combine)
    }
}

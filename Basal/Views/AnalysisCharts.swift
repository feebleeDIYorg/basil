import Charts
import SwiftUI

struct AnalysisCharts: View {
    let result: BasalAnalysisResult
    let trimmingLabel: String

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            ChartPanel(title: "Mittelwerte der stündlichen Infusionsrate (rot = getrimmt \(trimmingLabel))") {
                Chart(result.summaries) { summary in
                    LineMark(
                        x: .value("Stunde", summary.hourLabel),
                        y: .value("Mittelwert", summary.mean),
                        series: .value("Statistik", "Mittelwert")
                    )
                    .foregroundStyle(.blue)

                    PointMark(
                        x: .value("Stunde", summary.hourLabel),
                        y: .value("Mittelwert", summary.mean)
                    )
                    .foregroundStyle(.blue)

                    LineMark(
                        x: .value("Stunde", summary.hourLabel),
                        y: .value("Getrimmter Mittelwert", summary.trimmedMean),
                        series: .value("Statistik", "Getrimmter Mittelwert")
                    )
                    .foregroundStyle(.red)
                    .lineStyle(StrokeStyle(lineWidth: 2, dash: [6, 4]))

                    PointMark(
                        x: .value("Stunde", summary.hourLabel),
                        y: .value("Getrimmter Mittelwert", summary.trimmedMean)
                    )
                    .foregroundStyle(.red)
                }
                .chartYAxisLabel("Insulin (IE/h)")
                .chartXAxisLabel("Stunde")
                .chartLegend(position: .bottom)
                .frame(height: 280)
            }

            ChartPanel(title: "Median und 25/75% Perzentile") {
                Chart(result.summaries) { summary in
                    RuleMark(
                        x: .value("Stunde", summary.hourLabel),
                        yStart: .value("25% Perzentil", summary.q25),
                        yEnd: .value("75% Perzentil", summary.q75)
                    )
                    .foregroundStyle(.orange)

                    PointMark(
                        x: .value("Stunde", summary.hourLabel),
                        y: .value("Median", summary.median)
                    )
                    .foregroundStyle(.orange)
                }
                .chartYAxisLabel("Insulin (IE/h)")
                .chartXAxisLabel("Stunde")
                .frame(height: 280)
            }
        }
    }
}

private struct ChartPanel<Content: View>: View {
    let title: String
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title)
                .font(.headline)
            content
        }
        .padding()
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 8))
    }
}

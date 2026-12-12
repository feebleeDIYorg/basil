import Charts
import SwiftUI

/// Tagesprofil als Stufenlinie (so sieht ein Basalprofil an der Pumpe aus) mit dem Band
/// zwischen 25. und 75. Perzentil. Mit dem Finger über das Diagramm fahren wählt eine Stunde.
struct BasalProfileChart: View {
    let summaries: [HourlySummary]
    let statistic: SummaryStatistic
    let statisticTitle: String
    @Binding var selectedHour: Int?
    var height: CGFloat = 200

    @State private var rawSelection: Double?

    private struct Step: Identifiable {
        let hour: Double
        let value: Double
        let q25: Double
        let q75: Double
        var id: Double { hour }
    }

    /// Ein Punkt je Stunde plus ein Endpunkt bei 24, damit die letzte Stufe bis Mitternacht reicht.
    private var steps: [Step] {
        var steps = summaries.map {
            Step(hour: Double($0.hour), value: statistic.value(of: $0), q25: $0.q25, q75: $0.q75)
        }
        if let last = steps.last {
            steps.append(Step(hour: last.hour + 1, value: last.value, q25: last.q25, q75: last.q75))
        }
        return steps
    }

    private var selectedSummary: HourlySummary? {
        guard let selectedHour else { return nil }
        return summaries.first { $0.hour == selectedHour }
    }

    var body: some View {
        Chart {
            ForEach(steps) { step in
                AreaMark(
                    x: .value("Stunde", step.hour),
                    yStart: .value("25 %", step.q25),
                    yEnd: .value("75 %", step.q75)
                )
                .interpolationMethod(.stepEnd)
                .foregroundStyle(Color.accentColor.opacity(0.22))

                LineMark(
                    x: .value("Stunde", step.hour),
                    y: .value(statisticTitle, step.value)
                )
                .interpolationMethod(.stepEnd)
                .foregroundStyle(Color.accentColor)
                .lineStyle(StrokeStyle(lineWidth: 2.2, lineJoin: .round))
            }

            if let summary = selectedSummary {
                RectangleMark(
                    xStart: .value("Stunde", Double(summary.hour)),
                    xEnd: .value("Stunde", Double(summary.hour + 1))
                )
                .foregroundStyle(Color.accentColor.opacity(0.12))

                PointMark(
                    x: .value("Stunde", Double(summary.hour) + 0.5),
                    y: .value(statisticTitle, statistic.value(of: summary))
                )
                .foregroundStyle(Color.accentColor)
                .symbolSize(70)
            }
        }
        .chartXScale(domain: 0 ... 24)
        .chartXAxis {
            AxisMarks(values: [0, 6, 12, 18, 24]) { value in
                AxisGridLine()
                AxisValueLabel {
                    if let hour = value.as(Double.self) {
                        Text(String(format: "%02d", Int(hour)))
                    }
                }
            }
        }
        .chartYAxis {
            AxisMarks(position: .leading) { value in
                AxisGridLine()
                AxisValueLabel {
                    if let number = value.as(Double.self) {
                        Text(number.formatted(.number.precision(.fractionLength(1)).locale(Locale(identifier: "de_DE"))))
                    }
                }
            }
        }
        .chartXSelection(value: $rawSelection)
        .onChange(of: rawSelection) { _, newValue in
            guard let newValue else { return }
            let hour = Int(min(max(newValue, 0), 23.999))
            if hour != selectedHour {
                selectedHour = hour
            }
        }
        .sensoryFeedback(.selection, trigger: selectedHour)
        .frame(height: height)
        .accessibilityLabel("Stündliche Basalrate, \(statisticTitle) mit Band vom 25. bis 75. Perzentil")
    }
}

/// Kleine Legende unter dem Diagramm.
struct BasalProfileLegend: View {
    let statisticTitle: String

    var body: some View {
        HStack(spacing: 16) {
            HStack(spacing: 6) {
                Capsule().fill(Color.accentColor).frame(width: 16, height: 3)
                Text(statisticTitle)
            }
            HStack(spacing: 6) {
                RoundedRectangle(cornerRadius: 3).fill(Color.accentColor.opacity(0.22)).frame(width: 16, height: 10)
                Text("25–75 % der Tage")
            }
        }
        .font(.caption)
        .foregroundStyle(.secondary)
        .accessibilityElement(children: .combine)
    }
}

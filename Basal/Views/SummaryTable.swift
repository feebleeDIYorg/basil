import SwiftUI

struct SummaryTable: View {
    let result: BasalAnalysisResult
    let trimmingLabel: String

    private var columns: [(title: String, width: CGFloat)] {
        [
            ("Stunde", 120),
            ("Median", 96),
            ("25% Perzentil", 116),
            ("75% Perzentil", 116),
            ("Mittelwert", 104),
            ("Getrimmter Mittelwert (\(trimmingLabel))", 188)
        ]
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Stündliche Zusammenfassung (IE/h)")
                .font(.headline)

            ScrollView(.horizontal) {
                VStack(alignment: .leading, spacing: 0) {
                    tableHeader
                    Divider()

                    ForEach(result.summaries) { summary in
                        SummaryRow(values: [
                            summary.hourLabel,
                            summary.median.basalNumber,
                            summary.q25.basalNumber,
                            summary.q75.basalNumber,
                            summary.mean.basalNumber,
                            summary.trimmedMean.basalNumber
                        ], columns: columns)
                        Divider()
                    }

                    SummaryRow(values: [
                        "Gesamt (IE/Tag)",
                        result.total.median.basalNumber,
                        "-",
                        "-",
                        result.total.mean.basalNumber,
                        result.total.trimmedMean.basalNumber
                    ], columns: columns, isTotal: true)
                }
                .padding(.vertical, 4)
            }
            .accessibilityLabel("Stündliche Zusammenfassung, getrimmter Mittelwert \(trimmingLabel)")
        }
        .padding()
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 8))
    }

    private var tableHeader: some View {
        SummaryRow(values: columns.map(\.title), columns: columns, isHeader: true)
    }
}

private struct SummaryRow: View {
    let values: [String]
    let columns: [(title: String, width: CGFloat)]
    var isHeader = false
    var isTotal = false

    var body: some View {
        HStack(spacing: 12) {
            ForEach(Array(values.enumerated()), id: \.offset) { index, value in
                Text(value)
                    .font(isHeader || isTotal ? .subheadline.bold() : .subheadline.monospacedDigit())
                    .foregroundStyle(isHeader ? .secondary : .primary)
                    .frame(width: columns[index].width, alignment: index == 0 ? .leading : .trailing)
            }
        }
        .padding(.vertical, 9)
    }
}

private extension Double {
    var basalNumber: String {
        NumberFormatter.basal.string(from: NSNumber(value: self)) ?? String(format: "%.2f", self)
    }
}

private extension NumberFormatter {
    static let basal: NumberFormatter = {
        let formatter = NumberFormatter()
        formatter.locale = Locale(identifier: "de_DE")
        formatter.minimumFractionDigits = 2
        formatter.maximumFractionDigits = 2
        return formatter
    }()
}

import CoreTransferable
import Foundation
import UniformTypeIdentifiers

/// Stundenwerte als CSV zum Teilen. Semikolon und Dezimalkomma, damit deutsches Excel/Numbers
/// die Datei direkt richtig öffnet.
struct SummaryCSV: Transferable {
    let result: BasalAnalysisResult
    let trimmingLabel: String
    var createdAt = Date()

    /// Beginnt mit dem Erstelldatum, z. B. "2026-12-19 Basil-Stundenwerte.csv".
    var fileName: String {
        "\(createdAt.fileNameDate) Basil-Stundenwerte.csv"
    }

    var text: String {
        var lines = ["Stunde;Median;25 %;75 %;Mittelwert;Getrimmt \(trimmingLabel);Minimum;Maximum;Tage"]
        for summary in result.summaries {
            lines.append([
                summary.hourRangeLabel,
                summary.median.basalNumber,
                summary.q25.basalNumber,
                summary.q75.basalNumber,
                summary.mean.basalNumber,
                summary.trimmedMean.basalNumber,
                summary.minimum.basalNumber,
                summary.maximum.basalNumber,
                String(summary.dailyValues.count)
            ].joined(separator: ";"))
        }
        lines.append(["Summe (IE/Tag)", result.total.median.basalNumber, "", "", result.total.mean.basalNumber, result.total.trimmedMean.basalNumber, "", "", ""].joined(separator: ";"))
        return lines.joined(separator: "\n") + "\n"
    }

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .commaSeparatedText) { csv in
            Data(csv.text.utf8)
        }
        .suggestedFileName { $0.fileName }
    }
}

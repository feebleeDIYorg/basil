import Foundation
import Testing
@testable import Basal

/// Vergleich mit der ursprünglichen Shiny-App (app.R): Für eine synthetische CamAPS-Datei
/// (`Reference/synthetic_camaps.txt`) hat `Reference/reference.R` mit derselben Rechnung wie
/// app.R die Stundenwerte erzeugt (`Reference/app_r_reference.csv`). Basil muss dieselben
/// Zahlen liefern.
///
/// Der Zeitraum lässt den ersten und letzten Tag der Datei weg, weil Basil dort nur teilweise
/// erfasste Stunden bewusst nicht mitzählt. In der Datei hat jede Stunde mindestens einen
/// Eintrag: app.R legt Stundengrenzen nur dort an, wo es Einträge gibt, und würde sonst die
/// Einheiten einer leeren Stunde der Stunde davor zuschlagen.
@Suite("Vergleich mit app.R")
struct AppRReferenceTests {
    private static let directory = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent()
        .appendingPathComponent("Reference")

    private struct ReferenceRow {
        let trimming: Double
        let hour: Int
        let mean, trimmed, median, q25, q75, minimum, maximum: Double
        let dayCount: Int
    }

    private static func referenceRows() throws -> [ReferenceRow] {
        let csv = try String(contentsOf: directory.appendingPathComponent("app_r_reference.csv"), encoding: .utf8)
        return csv.split(whereSeparator: \.isNewline).dropFirst().map { line in
            let values = line.split(separator: ",").map { Double($0)! }
            return ReferenceRow(
                trimming: values[0], hour: Int(values[1]),
                mean: values[2], trimmed: values[3], median: values[4], q25: values[5], q75: values[6],
                minimum: values[7], maximum: values[8], dayCount: Int(values[9])
            )
        }
    }

    @Test("Stundenwerte stimmen mit app.R überein", arguments: [0.1, 0.25, 0.5])
    func matchesAppR(trimming: Double) throws {
        let berlin = TimeZone(identifier: "Europe/Berlin")!
        let content = try String(contentsOf: Self.directory.appendingPathComponent("synthetic_camaps.txt"), encoding: .utf8)
        let events = try CamAPSParser(timeZone: berlin).parse(content)

        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = berlin
        let start = calendar.date(from: DateComponents(year: 2025, month: 1, day: 7))!
        let end = calendar.date(from: DateComponents(year: 2025, month: 1, day: 14))!
        let result = try BasalAnalysisService(timeZone: berlin)
            .analyze(events: events, startDate: start, endDate: end, trimming: trimming)

        let expected = try Self.referenceRows().filter { abs($0.trimming - trimming) < 1e-9 }
        try #require(expected.count == 24)
        #expect(result.summaries.map(\.hour) == expected.map(\.hour))

        for (summary, row) in zip(result.summaries, expected) {
            let pairs: [(String, Double, Double)] = [
                ("Mittelwert", summary.mean, row.mean),
                ("Getrimmt", summary.trimmedMean, row.trimmed),
                ("Median", summary.median, row.median),
                ("25 %", summary.q25, row.q25),
                ("75 %", summary.q75, row.q75),
                ("Minimum", summary.minimum, row.minimum),
                ("Maximum", summary.maximum, row.maximum)
            ]
            for (name, actual, reference) in pairs {
                #expect(abs(actual - reference) < 1e-6, "Stunde \(row.hour), \(name): Basil \(actual), app.R \(reference)")
            }
            #expect(summary.dailyValues.count == row.dayCount, "Stunde \(row.hour): Anzahl Tage")
        }
    }
}

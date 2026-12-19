import Foundation
import PDFKit
import SwiftUI
import Testing
@testable import Basal

@MainActor
@Suite("PDF-Bericht und CSV")
struct AnalysisReportTests {
    @Test("Dateinamen beginnen mit dem Erstelldatum")
    func fileNamesStartWithCreationDate() {
        let created = Calendar.current.date(from: DateComponents(year: 2026, month: 12, day: 19, hour: 23, minute: 30))!
        #expect(makeReport(createdAt: created).fileName == "2026-12-19 Basil-Bericht.pdf")

        let csv = SummaryCSV(result: makeReport().result, trimmingLabel: "50 %", createdAt: created)
        #expect(csv.fileName == "2026-12-19 Basil-Stundenwerte.csv")
    }

    @Test("Zeitraum-Text")
    func rangeLabel() {
        #expect(makeReport().rangeLabel == "01.01.2025 – 30.01.2025 · 30 Tage")
        #expect(makeReport(dayCount: 1).rangeLabel == "01.01.2025 – 30.01.2025 · 1 Tag")
    }

    @Test("PDF hat eine Seite mit dem Berichtstext")
    func pdfHasOnePageWithReportText() throws {
        let data = AnalysisReportRenderer.pdfData(for: makeReport())
        #expect(data.starts(with: Data("%PDF".utf8)))

        let document = try #require(PDFDocument(data: data))
        #expect(document.pageCount == 1)

        let page = try #require(document.page(at: 0))
        let bounds = page.bounds(for: .mediaBox)
        #expect(abs(bounds.width - AnalysisReportView.pageWidth) < 0.5)
        #expect(abs(bounds.height - AnalysisReportView.pageHeight) < 0.5)

        let text = try #require(document.string)
        for expected in ["Basalraten-Auswertung", "01.01.2025", "30 Tage", "sample.txt", "Median", "Getr. 50 %", "Summe/Tag", "23–24 Uhr", "16,8"] {
            #expect(text.contains(expected), "\"\(expected)\" fehlt im PDF")
        }
    }

    /// Der Inhalt muss auf eine A4-Seite passen, sonst würde er beim Rendern verkleinert.
    @Test("Inhalt passt auf eine A4-Seite")
    func contentFitsOnOnePage() {
        let renderer = ImageRenderer(content: AnalysisReportView(report: makeReport(fileName: String(repeating: "lang", count: 40) + ".txt")))
        renderer.proposedSize = ProposedViewSize(width: AnalysisReportView.pageWidth, height: nil)
        var size = CGSize.zero
        renderer.render { renderedSize, _ in size = renderedSize }
        #expect(abs(size.width - AnalysisReportView.pageWidth) < 0.5)
        #expect(size.height <= AnalysisReportView.pageHeight + 0.5)
    }

    @Test("Teilen liefert ein PDF")
    func transferableExportsPDF() async throws {
        let data = try await AnalysisReportPDF(report: makeReport()).exported(as: .pdf)
        #expect(data.starts(with: Data("%PDF".utf8)))
    }

    /// Mit lokal vorhandenem CamAPS-Export: Bericht der letzten 14 Tage als Beispiel-PDF
    /// unter BasalTests/Fixtures/ ablegen (nicht im Repo) und an das Testergebnis hängen.
    @Test("Beispielbericht aus echter Datei", .enabled(if: Fixture.isAvailable, "BasalTests/Fixtures/camaps_fixture.txt fehlt"))
    func writesExampleReportFromFixture() throws {
        let events = try CamAPSParser().parse(Fixture.content())
        let service = BasalAnalysisService()
        let range = try service.availableDateRange(for: events)
        let start = max(range.lowerBound, Calendar.current.date(byAdding: .day, value: -13, to: range.upperBound)!)
        let result = try service.analyze(events: events, startDate: start, endDate: range.upperBound, trimming: 0.5)
        let days = (Calendar.current.dateComponents([.day], from: start, to: range.upperBound).day ?? 0) + 1

        let report = AnalysisReport(
            result: result, statistic: .median, trimming: 0.5, trimmingLabel: "50 %",
            startDate: start, endDate: range.upperBound, dayCount: days,
            sourceFileName: "camaps_fixture.txt", createdAt: Date(), appVersion: AnalysisReport.currentAppVersion
        )
        let data = AnalysisReportRenderer.pdfData(for: report)
        #expect(PDFDocument(data: data)?.pageCount == 1)
        try data.write(to: Fixture.directory.appendingPathComponent("Basil-Bericht-Beispiel.pdf"))
        Attachment.record(data, named: report.fileName)
    }

    // MARK: - Testdaten

    private func makeReport(dayCount: Int = 30, fileName: String = "sample.txt", createdAt: Date = Date()) -> AnalysisReport {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        let start = calendar.date(from: DateComponents(year: 2025, month: 1, day: 1))!
        let end = calendar.date(from: DateComponents(year: 2025, month: 1, day: 30))!

        let summaries = (0 ..< 24).map { hour in
            let rate = 0.5 + Double(hour) / 48
            return HourlySummary(
                hour: hour,
                mean: rate,
                trimmedMean: rate,
                median: rate,
                q25: rate - 0.1,
                q75: rate + 0.1,
                minimum: rate - 0.2,
                maximum: rate + 0.2,
                dailyValues: (0 ..< dayCount).map { day in
                    DailyHourValue(day: calendar.date(byAdding: .day, value: day, to: start)!, units: rate)
                }
            )
        }
        // Feste Tagessummen, damit der Test einen bekannten Wert im PDF suchen kann.
        let total = SummaryTotal(median: 16.8, mean: 17.75, trimmedMean: 17.7)

        return AnalysisReport(
            result: BasalAnalysisResult(summaries: summaries, total: total, segments: []),
            statistic: .median,
            trimming: 0.5,
            trimmingLabel: "50 %",
            startDate: start,
            endDate: end,
            dayCount: dayCount,
            sourceFileName: fileName,
            createdAt: createdAt,
            appVersion: "0.1.0 (1)"
        )
    }
}

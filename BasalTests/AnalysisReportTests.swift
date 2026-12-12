import PDFKit
import SwiftUI
import XCTest
@testable import Basal

@MainActor
final class AnalysisReportTests: XCTestCase {
    func testFileNamesStartWithCreationDate() {
        let created = Calendar.current.date(from: DateComponents(year: 2026, month: 12, day: 19, hour: 23, minute: 30))!
        XCTAssertEqual(makeReport(createdAt: created).fileName, "2026-12-19 Basil-Bericht.pdf")

        let csv = SummaryCSV(result: makeReport().result, trimmingLabel: "50 %", createdAt: created)
        XCTAssertEqual(csv.fileName, "2026-12-19 Basil-Stundenwerte.csv")
    }

    func testRangeLabel() {
        XCTAssertEqual(makeReport().rangeLabel, "01.01.2025 – 30.01.2025 · 30 Tage")
        XCTAssertEqual(makeReport(dayCount: 1).rangeLabel, "01.01.2025 – 30.01.2025 · 1 Tag")
    }

    func testPDFHasOnePageWithReportText() throws {
        let data = AnalysisReportRenderer.pdfData(for: makeReport())
        XCTAssertTrue(data.starts(with: Data("%PDF".utf8)))

        let document = try XCTUnwrap(PDFDocument(data: data))
        XCTAssertEqual(document.pageCount, 1)

        let page = try XCTUnwrap(document.page(at: 0))
        let bounds = page.bounds(for: .mediaBox)
        XCTAssertEqual(bounds.width, AnalysisReportView.pageWidth, accuracy: 0.5)
        XCTAssertEqual(bounds.height, AnalysisReportView.pageHeight, accuracy: 0.5)

        let text = try XCTUnwrap(document.string)
        for expected in ["Basalraten-Auswertung", "01.01.2025", "30 Tage", "sample.txt", "Median", "Getr. 50 %", "Summe/Tag", "23–24 Uhr", "16,8"] {
            XCTAssertTrue(text.contains(expected), "\"\(expected)\" fehlt im PDF")
        }
    }

    /// Der Inhalt muss auf eine A4-Seite passen, sonst würde er beim Rendern verkleinert.
    func testContentFitsOnOnePage() {
        let renderer = ImageRenderer(content: AnalysisReportView(report: makeReport(fileName: String(repeating: "lang", count: 40) + ".txt")))
        renderer.proposedSize = ProposedViewSize(width: AnalysisReportView.pageWidth, height: nil)
        var size = CGSize.zero
        renderer.render { renderedSize, _ in size = renderedSize }
        XCTAssertEqual(size.width, AnalysisReportView.pageWidth, accuracy: 0.5)
        XCTAssertLessThanOrEqual(size.height, AnalysisReportView.pageHeight + 0.5)
    }

    func testTransferableExportsPDF() async throws {
        let data = try await AnalysisReportPDF(report: makeReport()).exported(as: .pdf)
        XCTAssertTrue(data.starts(with: Data("%PDF".utf8)))
    }

    /// Mit lokal vorhandenem CamAPS-Export: Bericht der letzten 14 Tage als Beispiel-PDF
    /// unter BasalTests/Fixtures/ ablegen (nicht im Repo) und an das Testergebnis hängen.
    func testWritesExampleReportFromFixture() throws {
        let fixtures = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Fixtures")
        let fixture = fixtures.appendingPathComponent("camaps_fixture.txt")
        guard FileManager.default.fileExists(atPath: fixture.path) else {
            throw XCTSkip("BasalTests/Fixtures/camaps_fixture.txt fehlt, Beispielbericht übersprungen.")
        }
        let events = try CamAPSParser().parse(String(contentsOf: fixture, encoding: .utf8))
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
        XCTAssertEqual(PDFDocument(data: data)?.pageCount, 1)
        try data.write(to: fixtures.appendingPathComponent("Basil-Bericht-Beispiel.pdf"))

        let attachment = XCTAttachment(data: data, uniformTypeIdentifier: "com.adobe.pdf")
        attachment.name = report.fileName
        attachment.lifetime = .keepAlways
        add(attachment)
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

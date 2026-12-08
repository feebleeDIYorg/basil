import Foundation
import XCTest
@testable import Basal

final class BasalAnalysisServiceTests: XCTestCase {
    private let service = BasalAnalysisService(timeZone: TimeZone(identifier: "Europe/Berlin")!)

    func testSplitsSegmentsAcrossHourlyBoundaries() throws {
        let events = [
            event("01/01/2025 00:30", rate: 2),
            event("01/01/2025 02:30", rate: 4)
        ]

        let result = try service.analyze(
            events: events,
            startDate: date("01/01/2025 00:00"),
            endDate: date("01/01/2025 00:00"),
            trimming: 0
        )

        XCTAssertEqual(summary(in: result, hour: 0).mean, 1, accuracy: 0.000_1)
        XCTAssertEqual(summary(in: result, hour: 1).mean, 2, accuracy: 0.000_1)
        XCTAssertEqual(summary(in: result, hour: 2).mean, 1, accuracy: 0.000_1)
    }

    func testDateRangeIncludesSelectedEndDayAndMidnightCarryForward() throws {
        let events = [
            event("31/12/2024 23:30", rate: 2),
            event("01/01/2025 01:30", rate: 1),
            event("01/01/2025 02:30", rate: 3)
        ]

        let result = try service.analyze(
            events: events,
            startDate: date("01/01/2025 00:00"),
            endDate: date("01/01/2025 00:00"),
            trimming: 0
        )

        XCTAssertEqual(summary(in: result, hour: 0).mean, 2, accuracy: 0.000_1)
        XCTAssertEqual(summary(in: result, hour: 1).mean, 1.5, accuracy: 0.000_1)
        XCTAssertEqual(summary(in: result, hour: 2).mean, 0.5, accuracy: 0.000_1)
    }

    func testTrimmedMeanDropsSymmetricExtremes() throws {
        let events = [
            event("01/01/2025 00:00", rate: 1),
            event("01/01/2025 01:00", rate: 0),
            event("02/01/2025 00:00", rate: 2),
            event("02/01/2025 01:00", rate: 0),
            event("03/01/2025 00:00", rate: 100),
            event("03/01/2025 01:00", rate: 0)
        ]

        let result = try service.analyze(
            events: events,
            startDate: date("01/01/2025 00:00"),
            endDate: date("03/01/2025 00:00"),
            trimming: 0.34
        )

        let hourZero = summary(in: result, hour: 0)
        XCTAssertEqual(hourZero.mean, 34.333_333, accuracy: 0.000_1)
        XCTAssertEqual(hourZero.trimmedMean, 2, accuracy: 0.000_1)
        XCTAssertEqual(hourZero.median, 2, accuracy: 0.000_1)
        XCTAssertEqual(hourZero.q25, 1.5, accuracy: 0.000_1)
        XCTAssertEqual(hourZero.q75, 51, accuracy: 0.000_1)
        XCTAssertEqual(hourZero.dailyValues.map(\.units), [1, 2, 100])
    }

    func testTrimmedMeanAtFiftyPercentIsMedianLikeR() throws {
        let events = [
            event("01/01/2025 00:00", rate: 1),
            event("01/01/2025 01:00", rate: 0),
            event("02/01/2025 00:00", rate: 2),
            event("02/01/2025 01:00", rate: 0),
            event("03/01/2025 00:00", rate: 4),
            event("03/01/2025 01:00", rate: 0),
            event("04/01/2025 00:00", rate: 100),
            event("04/01/2025 01:00", rate: 0)
        ]

        let result = try service.analyze(
            events: events,
            startDate: date("01/01/2025 00:00"),
            endDate: date("04/01/2025 00:00"),
            trimming: 0.5
        )

        // Gerade Anzahl Tage: R liefert bei trim = 0.5 den Median (3), nicht den Mittelwert.
        XCTAssertEqual(summary(in: result, hour: 0).trimmedMean, 3, accuracy: 0.000_1)
    }

    func testHoursFollowClockTimeInOtherTimeZone() throws {
        let newYork = TimeZone(identifier: "America/New_York")!
        let parser = CamAPSParser(timeZone: newYork)
        let service = BasalAnalysisService(timeZone: newYork)
        let content = """
        Insulin_infusion ************************************************
        Time                        Rate
        (dd/mm/yyyy hh:mm)          (U/h)
        01/07/2025 05:30	2
        01/07/2025 07:00	1
        01/07/2025 08:00	0
        Glucose_concentration ********************************************
        """

        let events = try parser.parse(content)
        let range = try service.availableDateRange(for: events)
        let result = try service.analyze(events: events, startDate: range.lowerBound, endDate: range.upperBound, trimming: 0)

        // Die Stunden entsprechen der Uhrzeit in der Datei, unabhängig von der Zeitzone.
        XCTAssertEqual(summary(in: result, hour: 5).mean, 1, accuracy: 0.000_1)
        XCTAssertEqual(summary(in: result, hour: 6).mean, 2, accuracy: 0.000_1)
        XCTAssertEqual(summary(in: result, hour: 7).mean, 1, accuracy: 0.000_1)
    }

    func testFixtureProducesAllTwentyFourHoursAndTotals() throws {
        let parser = CamAPSParser(timeZone: TimeZone(identifier: "Europe/Berlin")!)
        let content = try fixtureContent()
        let events = try parser.parse(content)
        let range = try service.availableDateRange(for: events)

        let result = try service.analyze(
            events: events,
            startDate: range.lowerBound,
            endDate: range.upperBound,
            trimming: 0.1
        )

        XCTAssertEqual(result.summaries.map(\.hour), Array(0 ... 23))
        XCTAssertGreaterThan(result.total.mean, 0)
        XCTAssertGreaterThan(result.total.median, 0)
        XCTAssertGreaterThan(result.total.trimmedMean, 0)
    }

    func testInvalidDateRangeThrows() {
        let events = [
            event("01/01/2025 00:00", rate: 1),
            event("01/01/2025 01:00", rate: 0)
        ]

        XCTAssertThrowsError(try service.analyze(
            events: events,
            startDate: date("02/01/2025 00:00"),
            endDate: date("01/01/2025 00:00"),
            trimming: 0
        )) { error in
            XCTAssertEqual(error as? BasalAnalysisError, .invalidDateRange)
        }
    }

    private func summary(in result: BasalAnalysisResult, hour: Int) -> HourlySummary {
        result.summaries.first { $0.hour == hour }!
    }

    private func event(_ string: String, rate: Double) -> InfusionEvent {
        InfusionEvent(dateTime: date(string), rate: rate)
    }

    private func date(_ string: String) -> Date {
        formatter.date(from: string)!
    }

    private func fixtureContent() throws -> String {
        // Echte CamAPS-Daten liegen nicht im Repo (siehe README, Abschnitt Tests).
        // Die Datei wird nicht ins Test-Bundle kopiert, sondern im Simulator direkt neben dem
        // Quelltext gelesen.
        let url = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .appendingPathComponent("Fixtures/camaps_fixture.txt")
        guard FileManager.default.fileExists(atPath: url.path) else {
            throw XCTSkip("BasalTests/Fixtures/camaps_fixture.txt fehlt, Fixture-Test übersprungen.")
        }
        return try String(contentsOf: url, encoding: .utf8)
    }

    private var formatter: DateFormatter {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: "Europe/Berlin")!
        formatter.dateFormat = "dd/MM/yyyy HH:mm"
        return formatter
    }
}

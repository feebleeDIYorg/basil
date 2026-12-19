import Foundation
import Testing
@testable import Basal

@Suite("Berechnung")
struct BasalAnalysisServiceTests {
    private let service = BasalAnalysisService(timeZone: TimeZone(identifier: "Europe/Berlin")!)

    @Test("Segmente werden an Stundengrenzen geteilt")
    func splitsSegmentsAcrossHourlyBoundaries() throws {
        let events = [
            event("01/01/2025 00:00", rate: 1),
            event("01/01/2025 00:30", rate: 2),
            event("01/01/2025 02:30", rate: 4),
            event("01/01/2025 03:00", rate: 0)
        ]

        let result = try service.analyze(
            events: events,
            startDate: date("01/01/2025 00:00"),
            endDate: date("01/01/2025 00:00"),
            trimming: 0
        )

        #expect(abs(summary(in: result, hour: 0).mean - 1.5) < 0.000_1)
        #expect(abs(summary(in: result, hour: 1).mean - 2) < 0.000_1)
        #expect(abs(summary(in: result, hour: 2).mean - 3) < 0.000_1)
    }

    @Test("Zeitraum schließt Endtag ein, Rate läuft über Mitternacht weiter")
    func dateRangeIncludesSelectedEndDayAndMidnightCarryForward() throws {
        let events = [
            event("31/12/2024 23:30", rate: 2),
            event("01/01/2025 01:30", rate: 1),
            event("01/01/2025 02:30", rate: 3),
            event("01/01/2025 03:00", rate: 0)
        ]

        let result = try service.analyze(
            events: events,
            startDate: date("01/01/2025 00:00"),
            endDate: date("01/01/2025 00:00"),
            trimming: 0
        )

        #expect(abs(summary(in: result, hour: 0).mean - 2) < 0.000_1)
        #expect(abs(summary(in: result, hour: 1).mean - 1.5) < 0.000_1)
        #expect(abs(summary(in: result, hour: 2).mean - 2) < 0.000_1)
    }

    @Test("Nur teilweise erfasste Stunden am Dateirand zählen nicht")
    func partialHoursAtFileEdgesAreExcluded() throws {
        let events = [
            event("01/01/2025 00:08", rate: 1),
            event("01/01/2025 02:00", rate: 2),
            event("02/01/2025 14:37", rate: 0)
        ]

        let result = try service.analyze(
            events: events,
            startDate: date("01/01/2025 00:00"),
            endDate: date("02/01/2025 00:00"),
            trimming: 0
        )

        // 00:08–01:00 am ersten Tag fehlt, ebenso 14:00–14:37 am letzten Tag.
        #expect(summary(in: result, hour: 0).dailyValues.count == 1)
        #expect(summary(in: result, hour: 1).dailyValues.count == 2)
        #expect(summary(in: result, hour: 13).dailyValues.count == 2)
        #expect(summary(in: result, hour: 14).dailyValues.count == 1)
        #expect(abs(summary(in: result, hour: 0).mean - 2) < 0.000_1)
    }

    @Test("Getrimmter Mittelwert lässt Extreme symmetrisch weg")
    func trimmedMeanDropsSymmetricExtremes() throws {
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
        #expect(abs(hourZero.mean - 34.333_333) < 0.000_1)
        #expect(abs(hourZero.trimmedMean - 2) < 0.000_1)
        #expect(abs(hourZero.median - 2) < 0.000_1)
        #expect(abs(hourZero.q25 - 1.5) < 0.000_1)
        #expect(abs(hourZero.q75 - 51) < 0.000_1)
        #expect(hourZero.dailyValues.map(\.units) == [1, 2, 100])
    }

    @Test("50 % Trimming ergibt den Median wie in R")
    func trimmedMeanAtFiftyPercentIsMedianLikeR() throws {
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
        #expect(abs(summary(in: result, hour: 0).trimmedMean - 3) < 0.000_1)
    }

    @Test("Stunden folgen der Uhrzeit auch in anderer Zeitzone")
    func hoursFollowClockTimeInOtherTimeZone() throws {
        let newYork = TimeZone(identifier: "America/New_York")!
        let parser = CamAPSParser(timeZone: newYork)
        let service = BasalAnalysisService(timeZone: newYork)
        let content = """
        Insulin_infusion ************************************************
        Time                        Rate
        (dd/mm/yyyy hh:mm)          (U/h)
        01/07/2025 05:00	0
        01/07/2025 05:30	2
        01/07/2025 07:00	1
        01/07/2025 08:00	0
        Glucose_concentration ********************************************
        """

        let events = try parser.parse(content)
        let range = try service.availableDateRange(for: events)
        let result = try service.analyze(events: events, startDate: range.lowerBound, endDate: range.upperBound, trimming: 0)

        // Die Stunden entsprechen der Uhrzeit in der Datei, unabhängig von der Zeitzone.
        #expect(abs(summary(in: result, hour: 5).mean - 1) < 0.000_1)
        #expect(abs(summary(in: result, hour: 6).mean - 2) < 0.000_1)
        #expect(abs(summary(in: result, hour: 7).mean - 1) < 0.000_1)
    }

    @Test("Echte Datei ergibt 24 Stunden und Summen", .enabled(if: Fixture.isAvailable, "BasalTests/Fixtures/camaps_fixture.txt fehlt"))
    func fixtureProducesAllTwentyFourHoursAndTotals() throws {
        let parser = CamAPSParser(timeZone: TimeZone(identifier: "Europe/Berlin")!)
        let content = try Fixture.content()
        let events = try parser.parse(content)
        let range = try service.availableDateRange(for: events)

        let result = try service.analyze(
            events: events,
            startDate: range.lowerBound,
            endDate: range.upperBound,
            trimming: 0.1
        )

        #expect(result.summaries.map(\.hour) == Array(0 ... 23))
        #expect(result.total.mean > 0)
        #expect(result.total.median > 0)
        #expect(result.total.trimmedMean > 0)
    }

    @Test("Lange Lücken im Zeitraum werden gemeldet")
    func reportsLongGapsInRange() throws {
        // Bis 02:00 und ab 09:10 alle 2 Stunden ein Eintrag (normal), dazwischen 7 Std. 10 Min. nichts.
        // Am 2. Januar folgt eine weitere Lücke, die außerhalb des Zeitraums liegt.
        let times = ["01/01/2025 00:00", "01/01/2025 02:00", "01/01/2025 09:10", "01/01/2025 11:00",
                     "01/01/2025 13:00", "01/01/2025 15:00", "01/01/2025 17:00", "01/01/2025 19:00",
                     "01/01/2025 21:00", "01/01/2025 23:00", "02/01/2025 01:00", "02/01/2025 08:00"]
        let events = times.map { event($0, rate: 1) }

        let result = try service.analyze(
            events: events,
            startDate: date("01/01/2025 00:00"),
            endDate: date("01/01/2025 00:00"),
            trimming: 0
        )

        #expect(result.gaps == [DateInterval(start: date("01/01/2025 02:00"), end: date("01/01/2025 09:10"))])
    }

    /// Rate, Dauer in Stunden und das Ergebnis von R `round(rate * dauer, 3)`.
    private static let roundingCases: [(rate: Double, hours: Double, expected: Double)] = [
        (0.369, 10.0 / 60, 0.062),
        (0.069, 0.5, 0.034),
        (1.694, 0.25, 0.424),
        (0.642, 0.25, 0.16),
        (1.225, 0.5, 0.613),
        (0.135, 50.0 / 60, 0.113),
        (2.0, 1.0, 2.0)
    ]

    @Test("Rundung wie R", arguments: roundingCases)
    func roundsLikeR(rate: Double, hours: Double, expected: Double) {
        let value = rate * hours
        #expect(BasalAnalysisService.rounded(value, digits: 3) == expected)
    }

    @Test("Ungültiger Zeitraum wirft Fehler")
    func invalidDateRangeThrows() {
        let events = [
            event("01/01/2025 00:00", rate: 1),
            event("01/01/2025 01:00", rate: 0)
        ]

        #expect(throws: BasalAnalysisError.invalidDateRange) {
            try service.analyze(
                events: events,
                startDate: date("02/01/2025 00:00"),
                endDate: date("01/01/2025 00:00"),
                trimming: 0
            )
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

    private var formatter: DateFormatter {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: "Europe/Berlin")!
        formatter.dateFormat = "dd/MM/yyyy HH:mm"
        return formatter
    }
}

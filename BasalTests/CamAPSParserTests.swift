import Foundation
import Testing
@testable import Basal

@Suite("CamAPS-Datei lesen")
struct CamAPSParserTests {
    private let parser = CamAPSParser(timeZone: TimeZone(identifier: "Europe/Berlin")!)

    @Test("Echte Datei wird gelesen", .enabled(if: Fixture.isAvailable, "BasalTests/Fixtures/camaps_fixture.txt fehlt"))
    func parsesFixture() throws {
        let events = try parser.parse(Fixture.content())

        #expect(events.count > 7_000)
        #expect(abs((events.first?.rate ?? -1) - 0.382) < 0.000_1)

        let components = berlinCalendar.dateComponents([.day, .month, .year, .hour, .minute], from: try #require(events.first?.dateTime))
        #expect(components.day == 9)
        #expect(components.month == 11)
        #expect(components.year == 2024)
        #expect(components.hour == 0)
        #expect(components.minute == 4)
    }

    @Test("Fehlender Infusionsabschnitt ergibt lesbaren Fehler")
    func missingInfusionSectionThrowsReadableError() {
        let content = """
        Meal ************************************************************
        Time CHO
        Glucose_concentration ********************************************
        Time conc
        """

        let error = #expect(throws: CamAPSParserError.missingInfusionSection) {
            try parser.parse(content)
        }
        #expect(error?.errorDescription?.isEmpty == false)
    }

    @Test("Fehlender Glukoseabschnitt ergibt Fehler")
    func missingGlucoseSectionThrowsReadableError() {
        let content = """
        Insulin_infusion ************************************************
        Time Rate
        (dd/mm/yyyy hh:mm) (U/h)
        01/01/2025 00:00 1.0
        """

        #expect(throws: CamAPSParserError.missingGlucoseSection) {
            try parser.parse(content)
        }
    }

    @Test("Tabs, Leerzeichen und Dezimalkomma")
    func parsesRowsSeparatedByTabsOrSpaces() throws {
        let content = """
        Insulin_infusion ************************************************
        Time                        Rate
        (dd/mm/yyyy hh:mm)          (U/h)
        01/01/2025 00:00\t1.25
        01/01/2025 00:30    2,5

        Glucose_concentration ********************************************
        Time conc
        """

        let events = try parser.parse(content)

        #expect(events.map(\.rate) == [1.25, 2.5])
    }

    private var berlinCalendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Berlin")!
        return calendar
    }
}

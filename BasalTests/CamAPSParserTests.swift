import Foundation
import XCTest
@testable import Basal

final class CamAPSParserTests: XCTestCase {
    private let parser = CamAPSParser(timeZone: TimeZone(identifier: "Europe/Berlin")!)

    func testParsesBundledCamAPSFixture() throws {
        let events = try parser.parse(fixtureContent())

        XCTAssertGreaterThan(events.count, 7_000)
        XCTAssertEqual(events.first?.rate ?? -1, 0.382, accuracy: 0.000_1)

        let components = berlinCalendar.dateComponents([.day, .month, .year, .hour, .minute], from: try XCTUnwrap(events.first?.dateTime))
        XCTAssertEqual(components.day, 9)
        XCTAssertEqual(components.month, 11)
        XCTAssertEqual(components.year, 2024)
        XCTAssertEqual(components.hour, 0)
        XCTAssertEqual(components.minute, 4)
    }

    func testMissingInfusionSectionThrowsReadableError() {
        let content = """
        Meal ************************************************************
        Time CHO
        Glucose_concentration ********************************************
        Time conc
        """

        XCTAssertThrowsError(try parser.parse(content)) { error in
            XCTAssertEqual(error as? CamAPSParserError, .missingInfusionSection)
            XCTAssertNotNil(error.localizedDescription)
        }
    }

    func testMissingGlucoseSectionThrowsReadableError() {
        let content = """
        Insulin_infusion ************************************************
        Time Rate
        (dd/mm/yyyy hh:mm) (U/h)
        01/01/2025 00:00 1.0
        """

        XCTAssertThrowsError(try parser.parse(content)) { error in
            XCTAssertEqual(error as? CamAPSParserError, .missingGlucoseSection)
        }
    }

    func testParsesRowsSeparatedByTabsOrSpaces() throws {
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

        XCTAssertEqual(events.count, 2)
        XCTAssertEqual(events[0].rate, 1.25, accuracy: 0.000_1)
        XCTAssertEqual(events[1].rate, 2.5, accuracy: 0.000_1)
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

    private var berlinCalendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Berlin")!
        return calendar
    }
}

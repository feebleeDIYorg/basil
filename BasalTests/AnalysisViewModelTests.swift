import Foundation
import XCTest
@testable import Basal

@MainActor
final class AnalysisViewModelTests: XCTestCase {
    private var defaults: UserDefaults!
    private var suiteName: String!
    private var directory: URL!

    override func setUp() async throws {
        suiteName = "AnalysisViewModelTests-\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)
        directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    }

    override func tearDown() async throws {
        defaults.removePersistentDomain(forName: suiteName)
        try? FileManager.default.removeItem(at: directory)
    }

    func testDefaultTrimmingIsFiftyPercent() {
        let viewModel = makeViewModel()
        XCTAssertEqual(viewModel.trimming, 0.5, accuracy: 0.000_1)
        XCTAssertEqual(viewModel.trimmingPercentLabel, "50 %")
    }

    func testTrimmingIsRemembered() {
        makeViewModel().trimming = 0.2
        XCTAssertEqual(makeViewModel().trimming, 0.2, accuracy: 0.000_1)
    }

    func testPresetsCountBackFromLastDay() throws {
        let viewModel = makeViewModel()
        viewModel.importFile(from: try writeSample(days: 30))

        XCTAssertEqual(viewModel.activePreset, .all)
        XCTAssertEqual(viewModel.selectedDayCount, 30)

        viewModel.apply(.week)
        XCTAssertEqual(viewModel.activePreset, .week)
        XCTAssertEqual(viewModel.selectedDayCount, 7)
        XCTAssertEqual(viewModel.result?.summaries.first?.dailyValues.count, 7)

        viewModel.apply(.fourWeeks)
        XCTAssertEqual(viewModel.selectedDayCount, 28)
    }

    func testLastImportIsRestoredOnNextLaunch() throws {
        let first = makeViewModel()
        first.importFile(from: try writeSample(days: 3))
        XCTAssertTrue(first.hasImportedData)

        let second = makeViewModel()
        XCTAssertTrue(second.hasImportedData)
        XCTAssertEqual(second.importedFileName, "sample.txt")
        XCTAssertEqual(second.result?.summaries.count, 24)
    }

    func testFailedImportKeepsPreviousData() throws {
        let viewModel = makeViewModel()
        viewModel.importFile(from: try writeSample(days: 3))

        let broken = directory.appendingPathComponent("broken.txt")
        try "kein CamAPS".write(to: broken, atomically: true, encoding: .utf8)
        viewModel.importFile(from: broken)

        XCTAssertNotNil(viewModel.errorMessage)
        XCTAssertTrue(viewModel.hasImportedData)
        XCTAssertEqual(viewModel.importedFileName, "sample.txt")
    }

    private func makeViewModel() -> AnalysisViewModel {
        AnalysisViewModel(defaults: defaults, storageURL: directory.appendingPathComponent("LastImport.txt"))
    }

    /// Synthetischer Export: jede Stunde eine Rate, beginnend am 1. Januar 2025.
    private func writeSample(days: Int) throws -> URL {
        var lines = [
            "Insulin_infusion ************************************************",
            "Time Rate",
            "(dd/mm/yyyy hh:mm) (U/h)"
        ]
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        let start = calendar.date(from: DateComponents(year: 2025, month: 1, day: 1))!
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = calendar
        formatter.timeZone = .current
        formatter.dateFormat = "dd/MM/yyyy HH:mm"
        for hour in 0 ..< days * 24 {
            let date = calendar.date(byAdding: .hour, value: hour, to: start)!
            lines.append("\(formatter.string(from: date)) \(0.5 + Double(hour % 24) / 48)")
        }
        lines += ["", "Glucose_concentration ********************************************", "Time conc"]

        let url = directory.appendingPathComponent("sample.txt")
        try lines.joined(separator: "\n").write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    func testFiftyPercentTrimmingOffersOnlyMedian() {
        XCTAssertEqual(SummaryStatistic.selectable(trimming: 0.5), [.median, .mean])
        XCTAssertEqual(SummaryStatistic.trimmedMean.resolved(trimming: 0.5), .median)
        XCTAssertEqual(SummaryStatistic.mean.resolved(trimming: 0.5), .mean)
    }

    func testOtherTrimmingOffersMedianAndTrimmedMean() {
        XCTAssertEqual(SummaryStatistic.selectable(trimming: 0.25), [.median, .trimmedMean, .mean])
        XCTAssertEqual(SummaryStatistic.selectable(trimming: 0), [.median, .trimmedMean, .mean])
        XCTAssertEqual(SummaryStatistic.trimmedMean.resolved(trimming: 0.25), .trimmedMean)
        XCTAssertEqual(SummaryStatistic.mean.resolved(trimming: 0.25), .mean)
        XCTAssertEqual(SummaryStatistic.median.comparison, .mean)
        XCTAssertEqual(SummaryStatistic.mean.comparison, .median)
    }
}

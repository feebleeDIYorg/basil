import Foundation
import Testing
@testable import Basal

@MainActor
@Suite("Auswertung im ViewModel")
final class AnalysisViewModelTests {
    private let suiteName = "AnalysisViewModelTests-\(UUID().uuidString)"
    private let defaults: UserDefaults
    private let directory: URL

    init() throws {
        defaults = UserDefaults(suiteName: suiteName)!
        directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    }

    deinit {
        UserDefaults.standard.removePersistentDomain(forName: suiteName)
        try? FileManager.default.removeItem(at: directory)
    }

    @Test("Standard-Trimming ist 50 %")
    func defaultTrimmingIsFiftyPercent() {
        let viewModel = makeViewModel()
        #expect(abs(viewModel.trimming - 0.5) < 0.000_1)
        #expect(viewModel.trimmingPercentLabel == "50 %")
    }

    @Test("Trimming wird gemerkt")
    func trimmingIsRemembered() {
        makeViewModel().trimming = 0.2
        #expect(abs(makeViewModel().trimming - 0.2) < 0.000_1)
    }

    @Test("Schnellwahl zählt vom letzten Tag zurück")
    func presetsCountBackFromLastDay() async throws {
        let viewModel = makeViewModel()
        await viewModel.importFile(from: try writeSample(days: 30))

        #expect(viewModel.activePreset == .all)
        #expect(viewModel.selectedDayCount == 30)

        viewModel.apply(.week)
        await viewModel.waitForAnalysis()
        #expect(viewModel.activePreset == .week)
        #expect(viewModel.selectedDayCount == 7)
        #expect(viewModel.result?.summaries.first?.dailyValues.count == 7)

        viewModel.apply(.fourWeeks)
        #expect(viewModel.selectedDayCount == 28)
    }

    @Test("Letzte Datei ist beim nächsten Start wieder da")
    func lastImportIsRestoredOnNextLaunch() async throws {
        let first = makeViewModel()
        await first.importFile(from: try writeSample(days: 3))
        #expect(first.hasImportedData)

        let second = makeViewModel()
        #expect(!second.hasImportedData)
        await second.restoreLastImport()
        #expect(second.hasRestoredLastImport)
        #expect(second.hasImportedData)
        #expect(second.importedFileName == "sample.txt")
        #expect(second.result?.summaries.count == 24)
    }

    @Test("Ohne gemerkte Datei bleibt der Startbildschirm leer")
    func restoreWithoutStoredFile() async {
        let viewModel = makeViewModel()
        await viewModel.restoreLastImport()
        #expect(viewModel.hasRestoredLastImport)
        #expect(!viewModel.hasImportedData)
    }

    @Test("Fehlerhafte Datei behält die bisherigen Daten")
    func failedImportKeepsPreviousData() async throws {
        let viewModel = makeViewModel()
        await viewModel.importFile(from: try writeSample(days: 3))

        let broken = directory.appendingPathComponent("broken.txt")
        try "kein CamAPS".write(to: broken, atomically: true, encoding: .utf8)
        await viewModel.importFile(from: broken)

        #expect(viewModel.errorMessage != nil)
        #expect(viewModel.hasImportedData)
        #expect(viewModel.importedFileName == "sample.txt")
        #expect(!viewModel.isLoading)
    }

    @Test("Zeitraum-Änderung rechnet neu")
    func changingRangeRecalculates() async throws {
        let viewModel = makeViewModel()
        await viewModel.importFile(from: try writeSample(days: 10))
        let end = try #require(viewModel.availableDateRange?.upperBound)

        viewModel.startDate = end
        await viewModel.waitForAnalysis()
        #expect(viewModel.result?.summaries.first?.dailyValues.count == 1)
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

    @Test("Bei 50 % gibt es keinen getrimmten Mittelwert")
    func fiftyPercentTrimmingOffersOnlyMedian() {
        #expect(SummaryStatistic.selectable(trimming: 0.5) == [.median, .mean])
        #expect(SummaryStatistic.trimmedMean.resolved(trimming: 0.5) == .median)
        #expect(SummaryStatistic.mean.resolved(trimming: 0.5) == .mean)
    }

    @Test("Bei anderem Trimming ist der getrimmte Mittelwert wählbar", arguments: [0.0, 0.25])
    func otherTrimmingOffersMedianAndTrimmedMean(trimming: Double) {
        #expect(SummaryStatistic.selectable(trimming: trimming) == [.median, .trimmedMean, .mean])
        #expect(SummaryStatistic.trimmedMean.resolved(trimming: trimming) == .trimmedMean)
        #expect(SummaryStatistic.mean.resolved(trimming: trimming) == .mean)
    }

    @Test("Vergleichslinie ist immer die andere Kennzahl")
    func comparisonStatistic() {
        #expect(SummaryStatistic.median.comparison == .mean)
        #expect(SummaryStatistic.mean.comparison == .median)
    }
}

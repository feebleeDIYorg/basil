import Foundation

/// Alles, was der PDF-Bericht zeigt: das Ergebnis der Auswertung und die Angaben dazu.
/// Wird beim Teilen erzeugt und nur für das PDF gebraucht.
struct AnalysisReport: Equatable {
    let result: BasalAnalysisResult
    let statistic: SummaryStatistic
    let trimming: Double
    let trimmingLabel: String
    let startDate: Date
    let endDate: Date
    let dayCount: Int
    let sourceFileName: String?
    let createdAt: Date
    let appVersion: String

    var statisticTitle: String {
        statistic.title(trimmingLabel: trimmingLabel)
    }

    var rangeLabel: String {
        "\(startDate.fullGermanDate) – \(endDate.fullGermanDate) · \(dayCount) \(dayCount == 1 ? "Tag" : "Tage")"
    }

    var createdLabel: String {
        createdAt.formatted(
            .dateTime.day(.twoDigits).month(.twoDigits).year().hour(.twoDigits(amPM: .omitted)).minute(.twoDigits)
                .locale(Locale(identifier: "de_DE"))
        )
    }

    /// Beginnt mit dem Erstelldatum, z. B. "2026-12-19 Basil-Bericht.pdf".
    var fileName: String {
        "\(createdAt.fileNameDate) Basil-Bericht.pdf"
    }

    /// Version aus dem App-Bundle, z. B. "0.1.0 (12)".
    static var currentAppVersion: String {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "?"
        guard let build = info?["CFBundleVersion"] as? String else { return version }
        return "\(version) (\(build))"
    }
}

extension AnalysisReport {
    @MainActor
    init(viewModel: AnalysisViewModel, result: BasalAnalysisResult, statistic: SummaryStatistic, createdAt: Date = Date()) {
        self.init(
            result: result,
            statistic: statistic,
            trimming: viewModel.trimming,
            trimmingLabel: viewModel.trimmingPercentLabel,
            startDate: viewModel.startDate,
            endDate: viewModel.endDate,
            dayCount: viewModel.selectedDayCount,
            sourceFileName: viewModel.importedFileName,
            createdAt: createdAt,
            appVersion: Self.currentAppVersion
        )
    }
}

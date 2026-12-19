import Foundation
import Observation

/// Schnellwahl für den Zeitraum, gezählt vom letzten Tag in der Datei rückwärts.
enum DateRangePreset: Int, CaseIterable, Identifiable {
    case week = 7
    case twoWeeks = 14
    case fourWeeks = 28
    case all = 0

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .week: "7 Tage"
        case .twoWeeks: "14 Tage"
        case .fourWeeks: "28 Tage"
        case .all: "Alles"
        }
    }
}

/// Inhalt einer eingelesenen Datei. Wird abseits des Main Threads erzeugt.
private struct LoadedFile: Sendable {
    let content: String
    let events: [InfusionEvent]
    let range: ClosedRange<Date>
}

@MainActor
@Observable
final class AnalysisViewModel {
    static let defaultTrimming = 0.5

    private(set) var importedFileName: String?
    private(set) var importDate: Date?
    private(set) var availableDateRange: ClosedRange<Date>?
    // Jede Änderung an Zeitraum oder Trimming rechnet neu, im Hintergrund.
    var startDate = Date() { didSet { analyzeIfReady() } }
    var endDate = Date() { didSet { analyzeIfReady() } }
    var trimming: Double {
        didSet {
            defaults.set(trimming, forKey: Keys.trimming)
            analyzeIfReady()
        }
    }
    private(set) var result: BasalAnalysisResult?
    /// Eine Datei wird gerade eingelesen.
    private(set) var isLoading = false
    /// Die zuletzt geöffnete Datei wurde gesucht (gefunden oder nicht).
    private(set) var hasRestoredLastImport = false
    var errorMessage: String?
    var isImporting = false

    private var events: [InfusionEvent] = []

    @ObservationIgnored private let service = BasalAnalysisService()
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let storageURL: URL?
    @ObservationIgnored private var isUpdatingRange = false
    @ObservationIgnored private var analysisTask: Task<Void, Never>?

    private enum Keys {
        static let trimming = "trimming"
        static let fileName = "lastImportFileName"
        static let importDate = "lastImportDate"
    }

    init(defaults: UserDefaults = .standard, storageURL: URL? = AnalysisViewModel.defaultStorageURL) {
        self.defaults = defaults
        self.storageURL = storageURL
        trimming = defaults.object(forKey: Keys.trimming) as? Double ?? Self.defaultTrimming
    }

    var hasImportedData: Bool {
        !events.isEmpty
    }

    var trimmingPercentLabel: String {
        "\(Int((trimming * 100).rounded())) %"
    }

    /// Anzahl Kalendertage im gewählten Zeitraum, beide Enden eingeschlossen.
    var selectedDayCount: Int {
        let calendar = Calendar.current
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: startDate), to: calendar.startOfDay(for: endDate)).day ?? 0
        return days + 1
    }

    /// Die Schnellwahl, die zum aktuellen Zeitraum passt, sonst nil (eigener Zeitraum).
    var activePreset: DateRangePreset? {
        guard let range = availableDateRange else { return nil }
        // "Alles" zuerst, damit bei kurzen Dateien nicht "7 Tage" markiert ist.
        let candidates: [DateRangePreset] = [.all, .week, .twoWeeks, .fourWeeks]
        return candidates.first { dates(for: $0, in: range) == (startDate, endDate) }
    }

    func apply(_ preset: DateRangePreset) {
        guard let range = availableDateRange else { return }
        let (start, end) = dates(for: preset, in: range)
        setRange(start: start, end: end)
    }

    /// Liest eine Datei ein. Lesen und Auswerten laufen im Hintergrund; bis das Ergebnis
    /// da ist, bleibt die bisherige Auswertung stehen.
    func importFile(from url: URL) async {
        isLoading = true
        let didAccess = url.startAccessingSecurityScopedResource()
        defer {
            if didAccess {
                url.stopAccessingSecurityScopedResource()
            }
            removeIfInInbox(url)
            isLoading = false
        }

        do {
            let file = try await Self.readFile(at: url)
            apply(file)
            importedFileName = url.lastPathComponent
            importDate = Date()
            persist(content: file.content)
            errorMessage = nil
            await waitForAnalysis()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    /// Die zuletzt geöffnete Datei liegt nur auf dem Gerät (Application Support, geschützt),
    /// damit Basil beim nächsten Start gleich die Auswertung zeigt.
    func restoreLastImport() async {
        guard !hasRestoredLastImport else { return }
        defer { hasRestoredLastImport = true }
        guard let storageURL, let file = try? await Self.readFile(at: storageURL) else { return }
        // Wurde inzwischen eine Datei über "Öffnen in" geöffnet, hat sie Vorrang.
        guard events.isEmpty else { return }
        apply(file)
        importedFileName = defaults.string(forKey: Keys.fileName)
        importDate = defaults.object(forKey: Keys.importDate) as? Date
        await waitForAnalysis()
    }

    /// Wartet, bis die laufende Auswertung fertig ist.
    func waitForAnalysis() async {
        await analysisTask?.value
    }

    private func analyze() {
        analysisTask?.cancel()
        let service = service
        let events = events
        let startDate = startDate
        let endDate = endDate
        let trimming = trimming
        analysisTask = Task {
            let outcome = await Task.detached(priority: .userInitiated) {
                Result { try service.analyze(events: events, startDate: startDate, endDate: endDate, trimming: trimming) }
            }.value
            // Eine neuere Auswertung läuft schon, dieses Ergebnis ist veraltet.
            guard !Task.isCancelled else { return }
            switch outcome {
            case let .success(result):
                self.result = result
                errorMessage = nil
            case let .failure(error):
                result = nil
                errorMessage = error.localizedDescription
            }
        }
    }

    // MARK: - Laden und Merken

    nonisolated private static func readFile(at url: URL) async throws -> LoadedFile {
        try await Task.detached(priority: .userInitiated) {
            let content = try String(contentsOf: url, encoding: .utf8)
            let events = try CamAPSParser().parse(content)
            let range = try BasalAnalysisService().availableDateRange(for: events)
            return LoadedFile(content: content, events: events, range: range)
        }.value
    }

    private func apply(_ file: LoadedFile) {
        events = file.events
        availableDateRange = file.range
        setRange(start: file.range.lowerBound, end: file.range.upperBound)
    }

    private func persist(content: String) {
        defaults.set(importedFileName, forKey: Keys.fileName)
        defaults.set(importDate, forKey: Keys.importDate)
        guard let storageURL else { return }
        try? FileManager.default.createDirectory(at: storageURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? Data(content.utf8).write(to: storageURL, options: [.atomic, .completeFileProtection])
    }

    nonisolated static var defaultStorageURL: URL? {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first?
            .appendingPathComponent("LastImport.txt")
    }

    // MARK: - Zeitraum

    private func dates(for preset: DateRangePreset, in range: ClosedRange<Date>) -> (Date, Date) {
        guard preset != .all,
              let start = Calendar.current.date(byAdding: .day, value: -(preset.rawValue - 1), to: range.upperBound) else {
            return (range.lowerBound, range.upperBound)
        }
        return (max(start, range.lowerBound), range.upperBound)
    }

    private func setRange(start: Date, end: Date) {
        isUpdatingRange = true
        startDate = start
        endDate = end
        isUpdatingRange = false
        analyze()
    }

    private func analyzeIfReady() {
        guard !isUpdatingRange, !events.isEmpty else { return }
        analyze()
    }

    /// Über "Öffnen in" übergebene Dateien landen als Kopie in Documents/Inbox.
    /// Die Daten liegen danach im Speicher, die Kopie wird nicht mehr gebraucht.
    private func removeIfInInbox(_ url: URL) {
        guard let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first else { return }
        let inbox = documents.appendingPathComponent("Inbox", isDirectory: true).standardizedFileURL.path
        guard url.standardizedFileURL.path.hasPrefix(inbox + "/") else { return }
        try? FileManager.default.removeItem(at: url)
    }
}

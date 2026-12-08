import Foundation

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

@MainActor
final class AnalysisViewModel: ObservableObject {
    static let defaultTrimming = 0.5

    @Published private(set) var importedFileName: String?
    @Published private(set) var importDate: Date?
    @Published private(set) var availableDateRange: ClosedRange<Date>?
    // Jede Änderung an Zeitraum oder Trimming rechnet sofort neu.
    @Published var startDate = Date() { didSet { analyzeIfReady() } }
    @Published var endDate = Date() { didSet { analyzeIfReady() } }
    @Published var trimming: Double {
        didSet {
            defaults.set(trimming, forKey: Keys.trimming)
            analyzeIfReady()
        }
    }
    @Published private(set) var result: BasalAnalysisResult?
    @Published var errorMessage: String?
    @Published var isImporting = false

    private let parser = CamAPSParser()
    private let service = BasalAnalysisService()
    private let defaults: UserDefaults
    private let storageURL: URL?
    private var events: [InfusionEvent] = []
    private var isUpdatingRange = false

    private enum Keys {
        static let trimming = "trimming"
        static let fileName = "lastImportFileName"
        static let importDate = "lastImportDate"
    }

    init(defaults: UserDefaults = .standard, storageURL: URL? = AnalysisViewModel.defaultStorageURL) {
        self.defaults = defaults
        self.storageURL = storageURL
        trimming = defaults.object(forKey: Keys.trimming) as? Double ?? Self.defaultTrimming
        restoreLastImport()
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

    func importFile(from url: URL) {
        let didAccess = url.startAccessingSecurityScopedResource()
        defer {
            if didAccess {
                url.stopAccessingSecurityScopedResource()
            }
            removeIfInInbox(url)
        }

        do {
            let content = try String(contentsOf: url, encoding: .utf8)
            try load(content: content)
            importedFileName = url.lastPathComponent
            importDate = Date()
            persist(content: content)
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func analyze() {
        do {
            result = try service.analyze(
                events: events,
                startDate: startDate,
                endDate: endDate,
                trimming: trimming
            )
            errorMessage = nil
        } catch {
            result = nil
            errorMessage = error.localizedDescription
        }
    }

    // MARK: - Laden und Merken

    private func load(content: String) throws {
        let parsedEvents = try parser.parse(content)
        let range = try service.availableDateRange(for: parsedEvents)

        events = parsedEvents
        availableDateRange = range
        setRange(start: range.lowerBound, end: range.upperBound)
    }

    /// Die zuletzt geöffnete Datei liegt nur auf dem Gerät (Application Support, geschützt),
    /// damit Basil beim nächsten Start gleich die Auswertung zeigt.
    private func restoreLastImport() {
        guard let storageURL,
              let content = try? String(contentsOf: storageURL, encoding: .utf8),
              (try? load(content: content)) != nil else { return }
        importedFileName = defaults.string(forKey: Keys.fileName)
        importDate = defaults.object(forKey: Keys.importDate) as? Date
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

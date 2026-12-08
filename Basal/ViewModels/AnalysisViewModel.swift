import Foundation

@MainActor
final class AnalysisViewModel: ObservableObject {
    @Published var importedFileName: String?
    @Published var availableDateRange: ClosedRange<Date>?
    // Jede Änderung an Zeitraum oder Trimming rechnet sofort neu.
    @Published var startDate = Date() { didSet { analyzeIfReady() } }
    @Published var endDate = Date() { didSet { analyzeIfReady() } }
    @Published var trimming = 0.1 { didSet { analyzeIfReady() } }
    @Published var result: BasalAnalysisResult?
    @Published var errorMessage: String?
    @Published var isImporting = false

    private let parser = CamAPSParser()
    private let service = BasalAnalysisService()
    private var events: [InfusionEvent] = []
    private var isApplyingImport = false

    var hasImportedData: Bool {
        !events.isEmpty
    }

    var trimmingPercentLabel: String {
        "\(Int((trimming * 100).rounded())) %"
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
            let parsedEvents = try parser.parse(content)
            let range = try service.availableDateRange(for: parsedEvents)

            isApplyingImport = true
            events = parsedEvents
            importedFileName = url.lastPathComponent
            availableDateRange = range
            startDate = range.lowerBound
            endDate = range.upperBound
            isApplyingImport = false
            errorMessage = nil

            analyze()
        } catch {
            result = nil
            events = []
            importedFileName = nil
            availableDateRange = nil
            errorMessage = error.localizedDescription
        }
    }

    private func analyzeIfReady() {
        guard !isApplyingImport, !events.isEmpty else { return }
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
}

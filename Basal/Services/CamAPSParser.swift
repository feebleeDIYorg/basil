import Foundation

enum CamAPSParserError: LocalizedError, Equatable {
    case missingInfusionSection
    case missingGlucoseSection
    case emptyInfusionSection
    case noReadableInfusionRows

    var errorDescription: String? {
        switch self {
        case .missingInfusionSection:
            "Die Datei enthält keinen Abschnitt 'Insulin_infusion'."
        case .missingGlucoseSection:
            "Die Datei enthält keinen Abschnitt 'Glucose_concentration'."
        case .emptyInfusionSection:
            "Der Abschnitt 'Insulin_infusion' enthält keine Datenzeilen."
        case .noReadableInfusionRows:
            "Im Abschnitt 'Insulin_infusion' konnten keine lesbaren Zeitpunkte und Raten gefunden werden."
        }
    }
}

struct CamAPSParser {
    private let timeZone: TimeZone
    private let dateFormatter: DateFormatter

    // CamAPS schreibt lokale Uhrzeiten ohne Zeitzone. Sie werden in der Zeitzone des Geräts
    // gelesen, damit Sommerzeitwechsel dort richtig gerechnet werden.
    init(timeZone: TimeZone = .current) {
        self.timeZone = timeZone
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = timeZone
        formatter.dateFormat = "dd/MM/yyyy HH:mm"
        dateFormatter = formatter
    }

    func parse(_ content: String) throws -> [InfusionEvent] {
        let lines = content.components(separatedBy: .newlines)
        guard let sectionLine = lines.firstIndex(where: { $0.range(of: #"^Insulin_infusion \*+$"#, options: .regularExpression) != nil }) else {
            throw CamAPSParserError.missingInfusionSection
        }
        guard let glucoseLine = lines.firstIndex(where: { $0.range(of: #"^Glucose_concentration \*+$"#, options: .regularExpression) != nil }) else {
            throw CamAPSParserError.missingGlucoseSection
        }

        let dataStart = sectionLine + 3
        guard dataStart < glucoseLine else {
            throw CamAPSParserError.emptyInfusionSection
        }

        let rows = lines[dataStart ..< glucoseLine]
        guard rows.contains(where: { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }) else {
            throw CamAPSParserError.emptyInfusionSection
        }

        let events = rows.compactMap(parseInfusionRow)
            .sorted { $0.dateTime < $1.dateTime }

        guard !events.isEmpty else {
            throw CamAPSParserError.noReadableInfusionRows
        }

        return events
    }

    private func parseInfusionRow(_ row: String) -> InfusionEvent? {
        let trimmed = row.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        let columns = trimmed.components(separatedBy: .whitespaces).filter { !$0.isEmpty }
        guard columns.count >= 3 else { return nil }

        let dateString = "\(columns[0]) \(columns[1])"
        let normalizedRate = columns[2].replacingOccurrences(of: ",", with: ".")

        guard let date = dateFormatter.date(from: dateString),
              let rate = Double(normalizedRate) else {
            return nil
        }

        return InfusionEvent(dateTime: date, rate: rate)
    }
}

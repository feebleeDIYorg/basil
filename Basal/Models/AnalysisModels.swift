import Foundation

struct InfusionEvent: Equatable {
    let dateTime: Date
    let rate: Double
}

struct InfusionSegment: Equatable {
    let start: Date
    let end: Date
    let rate: Double
    let hours: Double
    let units: Double
}

struct HourlySummary: Equatable, Identifiable {
    let hour: Int
    let mean: Double
    let trimmedMean: Double
    let median: Double
    let q25: Double
    let q75: Double
    let minimum: Double
    let maximum: Double
    /// Infundierte Einheiten dieser Stunde an jedem Tag des Zeitraums, nach Tag sortiert.
    let dailyValues: [DailyHourValue]

    var id: Int { hour }
    var hourLabel: String { String(format: "%02d", hour) }
    var hourRangeLabel: String { String(format: "%02d–%02d Uhr", hour, hour + 1) }
}

struct DailyHourValue: Equatable, Identifiable {
    let day: Date
    let units: Double

    var id: Date { day }
}

/// Die Kennzahl, die Diagramm, Liste und Tagessumme zeigen.
enum SummaryStatistic: String, CaseIterable, Identifiable {
    case median
    case trimmedMean
    case mean

    var id: String { rawValue }

    /// Kennzahlen, die bei diesem Trimming-Anteil zur Auswahl stehen. Bei 50 % ist der
    /// getrimmte Mittelwert gleich dem Median, dann gibt es Median und Mittelwert. Bei
    /// anderen Anteilen kommt der getrimmte Mittelwert dazu.
    static func selectable(trimming: Double) -> [SummaryStatistic] {
        isMedianTrimming(trimming) ? [.median, .mean] : [.median, .trimmedMean, .mean]
    }

    /// Die Vergleichslinie im Diagramm: der Mittelwert, oder der Median, wenn der
    /// Mittelwert schon die Hauptlinie ist. So sind Median und Mittelwert immer
    /// gemeinsam zu sehen.
    var comparison: SummaryStatistic {
        self == .mean ? .median : .mean
    }

    /// Die tatsächlich gezeigte Kennzahl: die gemerkte Wahl, falls sie bei diesem
    /// Trimming wählbar ist, sonst der Median.
    func resolved(trimming: Double) -> SummaryStatistic {
        Self.selectable(trimming: trimming).contains(self) ? self : .median
    }

    static func isMedianTrimming(_ trimming: Double) -> Bool {
        Int((trimming * 100).rounded()) >= 50
    }

    func title(trimmingLabel: String) -> String {
        switch self {
        case .median: "Median"
        case .trimmedMean: "Getrimmt \(trimmingLabel)"
        case .mean: "Mittelwert"
        }
    }

    func value(of summary: HourlySummary) -> Double {
        switch self {
        case .median: summary.median
        case .trimmedMean: summary.trimmedMean
        case .mean: summary.mean
        }
    }

    func value(of total: SummaryTotal) -> Double {
        switch self {
        case .median: total.median
        case .trimmedMean: total.trimmedMean
        case .mean: total.mean
        }
    }
}

struct SummaryTotal: Equatable {
    let median: Double
    let mean: Double
    let trimmedMean: Double
}

struct BasalAnalysisResult: Equatable {
    let summaries: [HourlySummary]
    let total: SummaryTotal
    let segments: [InfusionSegment]
    /// Lange Abschnitte ohne Eintrag im Zeitraum. Basil rechnet dort mit der letzten Rate
    /// weiter, das stimmt aber nicht, wenn die Pumpe in der Zeit getrennt war.
    var gaps: [DateInterval] = []
}

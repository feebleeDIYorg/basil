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

    var id: Int { hour }
    var hourLabel: String { String(format: "%02d", hour) }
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
}

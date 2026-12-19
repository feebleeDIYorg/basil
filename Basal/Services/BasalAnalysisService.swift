import Foundation

enum BasalAnalysisError: LocalizedError, Equatable {
    case noEvents
    case invalidDateRange
    case noDataInSelectedRange

    var errorDescription: String? {
        switch self {
        case .noEvents:
            "Es wurden keine Infusionsdaten gefunden."
        case .invalidDateRange:
            "Der gewählte Zeitraum ist ungültig."
        case .noDataInSelectedRange:
            "Für den gewählten Zeitraum liegen keine auswertbaren Infusionsdaten vor."
        }
    }
}

struct BasalAnalysisService {
    private let calendar: Calendar

    // CamAPS schreibt lokale Uhrzeiten ohne Zeitzone. Sie werden in der Zeitzone des Geräts
    // gelesen, damit Sommerzeitwechsel dort richtig gerechnet werden.
    init(timeZone: TimeZone = .current) {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        self.calendar = calendar
    }

    func availableDateRange(for events: [InfusionEvent]) throws -> ClosedRange<Date> {
        guard let first = events.map(\.dateTime).min(),
              let last = events.map(\.dateTime).max() else {
            throw BasalAnalysisError.noEvents
        }

        return calendar.startOfDay(for: first) ... calendar.startOfDay(for: last)
    }

    func analyze(events: [InfusionEvent], startDate: Date, endDate: Date, trimming: Double) throws -> BasalAnalysisResult {
        guard !events.isEmpty else { throw BasalAnalysisError.noEvents }

        let rangeStart = calendar.startOfDay(for: startDate)
        let rangeEndStart = calendar.startOfDay(for: endDate)
        guard rangeStart <= rangeEndStart else { throw BasalAnalysisError.invalidDateRange }

        let rangeEnd = calendar.date(byAdding: DateComponents(day: 1, second: -1), to: rangeEndStart) ?? rangeEndStart
        let segments = buildSegments(from: events)
        let selectedSegments = segments.filter { $0.start >= rangeStart && $0.start <= rangeEnd }
        guard !selectedSegments.isEmpty else { throw BasalAnalysisError.noDataInSelectedRange }

        let hourlySums = sumUnitsByDateAndHour(selectedSegments)
        let valuesByHour = Dictionary(grouping: hourlySums, by: \.hour)

        let summaries = valuesByHour.keys.sorted().map { hour in
            makeSummary(hour: hour, values: valuesByHour[hour] ?? [], trimming: trimming)
        }

        guard !summaries.isEmpty else { throw BasalAnalysisError.noDataInSelectedRange }

        let total = SummaryTotal(
            median: summaries.reduce(0) { $0 + $1.median },
            mean: summaries.reduce(0) { $0 + $1.mean },
            trimmedMean: summaries.reduce(0) { $0 + $1.trimmedMean }
        )

        return BasalAnalysisResult(
            summaries: summaries,
            total: total,
            segments: selectedSegments,
            gaps: gaps(in: events, from: rangeStart, to: rangeEnd)
        )
    }

    /// Ab dieser Dauer ohne Eintrag weist Basil auf eine Lücke hin. CamAPS schreibt sonst
    /// etwa alle 10 Minuten, bei gleichbleibender Rate in älteren Exporten auch mal 2 Stunden nicht.
    static let gapThreshold: TimeInterval = 3 * 3_600

    /// Abstände zwischen zwei Einträgen, die mindestens `gapThreshold` lang sind und in den
    /// gewählten Zeitraum fallen.
    func gaps(in events: [InfusionEvent], from start: Date, to end: Date) -> [DateInterval] {
        let dates = events.map(\.dateTime).sorted()
        return zip(dates, dates.dropFirst()).compactMap { current, next in
            guard next.timeIntervalSince(current) >= Self.gapThreshold,
                  next > start, current < end else { return nil }
            return DateInterval(start: current, end: next)
        }
    }

    private func buildSegments(from events: [InfusionEvent]) -> [InfusionSegment] {
        let sortedEvents = events.sorted { $0.dateTime < $1.dateTime }
        guard let first = sortedEvents.first?.dateTime,
              let last = sortedEvents.last?.dateTime else {
            return []
        }

        var eventRatesByDate: [Date: Double] = [:]
        sortedEvents.forEach { eventRatesByDate[$0.dateTime] = $0.rate }

        var timeline = Set(eventRatesByDate.keys)
        var boundary = calendar.startOfDay(for: first)
        while boundary <= last {
            timeline.insert(boundary)
            guard let next = calendar.date(byAdding: .hour, value: 1, to: boundary) else { break }
            boundary = next
        }

        let sortedTimeline = timeline.sorted()
        var filledPoints: [(date: Date, rate: Double)] = []
        var currentRate: Double?

        for date in sortedTimeline {
            if let eventRate = eventRatesByDate[date] {
                currentRate = eventRate
                filledPoints.append((date, eventRate))
            } else if let currentRate {
                filledPoints.append((date, currentRate))
            }
        }

        guard filledPoints.count > 1 else { return [] }

        return zip(filledPoints, filledPoints.dropFirst()).compactMap { current, next in
            let hours = next.date.timeIntervalSince(current.date) / 3_600
            guard hours > 0 else { return nil }

            return InfusionSegment(
                start: current.date,
                end: next.date,
                rate: current.rate,
                hours: hours,
                units: Self.rounded(current.rate * hours, digits: 3)
            )
        }
    }

    private struct HourlyUnits {
        let day: Date
        let hour: Int
        let units: Double
    }

    private func sumUnitsByDateAndHour(_ segments: [InfusionSegment]) -> [HourlyUnits] {
        let grouped = Dictionary(grouping: segments) { segment in
            HourKey(
                day: calendar.startOfDay(for: segment.start),
                hour: calendar.component(.hour, from: segment.start)
            )
        }

        return grouped.compactMap { key, segments in
            // Stunden am Anfang und Ende der Datei sind oft nur teilweise erfasst (z. B. erster
            // Eintrag um 00:08) und würden den Wert dieser Stunde nach unten ziehen. Sie zählen
            // nur, wenn die ganze Stunde abgedeckt ist. Bei der Zeitumstellung im Herbst
            // kommt eine Stunde doppelt vor, die bleibt wie bisher drin.
            let coveredHours = segments.reduce(0) { $0 + $1.hours }
            guard coveredHours >= Self.minimumHourCoverage else { return nil }
            return HourlyUnits(
                day: key.day,
                hour: key.hour,
                units: segments.reduce(0) { $0 + $1.units }
            )
        }
    }

    /// Kleine Toleranz für Rundung, eine Stunde gilt ab 59 Minuten und 56 Sekunden als vollständig.
    static let minimumHourCoverage = 0.999

    private struct HourKey: Hashable {
        let day: Date
        let hour: Int
    }

    private func makeSummary(hour: Int, values: [HourlyUnits], trimming: Double) -> HourlySummary {
        let sorted = values.map(\.units).sorted()

        return HourlySummary(
            hour: hour,
            mean: mean(sorted),
            trimmedMean: trimmedMean(sorted, trimming: trimming),
            median: quantile(sorted, probability: 0.5),
            q25: quantile(sorted, probability: 0.25),
            q75: quantile(sorted, probability: 0.75),
            minimum: sorted.first ?? 0,
            maximum: sorted.last ?? 0,
            dailyValues: values
                .sorted { $0.day < $1.day }
                .map { DailyHourValue(day: $0.day, units: $0.units) }
        )
    }

    private func mean(_ sortedValues: [Double]) -> Double {
        guard !sortedValues.isEmpty else { return 0 }
        return sortedValues.reduce(0, +) / Double(sortedValues.count)
    }

    private func trimmedMean(_ sortedValues: [Double], trimming: Double) -> Double {
        guard !sortedValues.isEmpty else { return 0 }
        // Wie R `mean(x, trim =)`: ab 50 % Trimming ist das Ergebnis der Median.
        guard trimming < 0.5 - 1e-9 else { return quantile(sortedValues, probability: 0.5) }
        let boundedTrim = max(trimming, 0)
        let dropCount = Int(floor(Double(sortedValues.count) * boundedTrim))
        let remaining = sortedValues.dropFirst(dropCount).dropLast(dropCount)
        return mean(Array(remaining.isEmpty ? sortedValues[...] : remaining))
    }

    private func quantile(_ sortedValues: [Double], probability: Double) -> Double {
        guard let first = sortedValues.first else { return 0 }
        guard sortedValues.count > 1 else { return first }

        let boundedProbability = min(max(probability, 0), 1)
        let position = (Double(sortedValues.count - 1) * boundedProbability) + 1
        let lowerIndex = Int(floor(position)) - 1
        let upperIndex = Int(ceil(position)) - 1

        if lowerIndex == upperIndex {
            return sortedValues[lowerIndex]
        }

        let fraction = position - floor(position)
        return sortedValues[lowerIndex] + fraction * (sortedValues[upperIndex] - sortedValues[lowerIndex])
    }

    /// Rundet wie R (ab 4.0, `round(x, digits)`): von den beiden Nachbarwerten mit `digits`
    /// Nachkommastellen gewinnt der, der in Gleitkomma-Rechnung näher an `value` liegt, bei
    /// Gleichstand der gerade. So entstehen dieselben Einheiten wie in der Shiny-App, auch bei
    /// Werten wie 0,0345, die als Double knapp unter oder über der Mitte liegen.
    static func rounded(_ value: Double, digits: Int) -> Double {
        let multiplier = pow(10, Double(digits))
        let scaled = value * multiplier
        let lowerStep = scaled.rounded(.down)
        let lower = lowerStep / multiplier
        let upper = scaled.rounded(.up) / multiplier
        let distanceUp = upper - value
        let distanceDown = value - lower
        let lowerIsOdd = lowerStep.truncatingRemainder(dividingBy: 2) != 0
        return distanceUp < distanceDown || (distanceUp == distanceDown && lowerIsOdd) ? upper : lower
    }
}

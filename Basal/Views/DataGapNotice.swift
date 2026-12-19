import SwiftUI

/// Hinweis auf lange Abschnitte ohne Eintrag im gewählten Zeitraum.
struct DataGapNotice: View {
    let gaps: [DateInterval]

    /// Höchstens so viele Lücken einzeln aufführen, den Rest nur zählen.
    private let listedLimit = 3

    private var title: String {
        gaps.count == 1 ? "Lücke in den Daten" : "\(gaps.count) Lücken in den Daten"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label(title, systemImage: "exclamationmark.triangle.fill")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.orange)

            ForEach(gaps.prefix(listedLimit), id: \.start) { gap in
                Text(gap.gapLabel)
                    .font(.subheadline)
                    .monospacedDigit()
            }
            if gaps.count > listedLimit {
                Text("und \(gaps.count - listedLimit) weitere")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            Text("Dort rechnet Basil mit der letzten Rate weiter. War die Pumpe in der Zeit getrennt, sind die betroffenen Stunden zu hoch.")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 2)
        .accessibilityElement(children: .combine)
    }
}

extension DateInterval {
    /// z. B. "17.06., 09:10 – 12:00 · 2 Std. 50 Min."
    var gapLabel: String {
        let locale = Locale(identifier: "de_DE")
        let day = start.formatted(.dateTime.day(.twoDigits).month(.twoDigits).locale(locale))
        let time = Date.FormatStyle.dateTime.hour(.twoDigits(amPM: .omitted)).minute(.twoDigits).locale(locale)
        let sameDay = Calendar.current.isDate(start, inSameDayAs: end)
        let endText = sameDay ? end.formatted(time) : "\(end.formatted(.dateTime.day(.twoDigits).month(.twoDigits).locale(locale))), \(end.formatted(time))"
        let minutes = Int((duration / 60).rounded())
        let durationText = minutes % 60 == 0 ? "\(minutes / 60) Std." : "\(minutes / 60) Std. \(minutes % 60) Min."
        return "\(day), \(start.formatted(time)) – \(endText) · \(durationText)"
    }
}

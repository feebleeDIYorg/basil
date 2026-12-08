import SwiftUI

/// Eine Stunde in der Liste: Uhrzeit, Streuung als kleiner Balken, Wert.
struct HourRow: View {
    let summary: HourlySummary
    let value: Double
    /// Gemeinsamer Maßstab für alle Balken (größtes 75. Perzentil).
    let scaleMaximum: Double

    var body: some View {
        HStack(spacing: 12) {
            Text(summary.hourRangeLabel)
                .monospacedDigit()
                .frame(minWidth: 92, alignment: .leading)

            RangeBar(low: summary.q25, high: summary.q75, value: value, maximum: scaleMaximum)
                .frame(width: 64, height: 10)
                .accessibilityHidden(true)

            Spacer(minLength: 8)

            Text(value.basalNumber)
                .fontWeight(.semibold)
                .monospacedDigit()

            Image(systemName: "chevron.right")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.tertiary)
                .accessibilityHidden(true)
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityValue("\(value.basalNumber) Einheiten pro Stunde, 25 bis 75 Prozent: \(summary.q25.basalNumber) bis \(summary.q75.basalNumber)")
        .accessibilityHint("Zeigt alle Kennzahlen dieser Stunde")
    }
}

private struct RangeBar: View {
    let low: Double
    let high: Double
    let value: Double
    let maximum: Double

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            let scale = maximum > 0 ? width / maximum : 0
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Color(.systemFill))
                    .frame(height: 6)
                Capsule()
                    .fill(Color.accentColor.opacity(0.3))
                    .frame(width: max((high - low) * scale, 3), height: 6)
                    .offset(x: low * scale)
                RoundedRectangle(cornerRadius: 1.5)
                    .fill(Color.accentColor)
                    .frame(width: 3, height: 10)
                    .offset(x: min(max(value * scale - 1.5, 0), width - 3))
            }
            .frame(maxHeight: .infinity)
        }
    }
}

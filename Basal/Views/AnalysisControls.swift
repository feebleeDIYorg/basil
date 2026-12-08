import SwiftUI

struct AnalysisControls: View {
    @ObservedObject var viewModel: AnalysisViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            if let range = viewModel.availableDateRange {
                HStack(alignment: .firstTextBaseline, spacing: 16) {
                    DatePicker("Von", selection: $viewModel.startDate, in: range, displayedComponents: .date)
                    DatePicker("Bis", selection: $viewModel.endDate, in: range, displayedComponents: .date)
                }
            }

            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Trimming-Anteil")
                    Spacer()
                    Text(viewModel.trimmingPercentLabel)
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                }
                Slider(value: $viewModel.trimming, in: 0 ... 0.5, step: 0.05)
            }

            Button {
                viewModel.analyze()
            } label: {
                Label("Analyse aktualisieren", systemImage: "chart.xyaxis.line")
            }
            .buttonStyle(.borderedProminent)
        }
        .padding()
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 8))
    }
}

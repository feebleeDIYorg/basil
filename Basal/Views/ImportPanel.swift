import SwiftUI

struct ImportPanel: View {
    @ObservedObject var viewModel: AnalysisViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 12) {
                Button {
                    viewModel.isImporting = true
                } label: {
                    Label("CamAPS-Datei importieren", systemImage: "square.and.arrow.down")
                }
                .buttonStyle(.borderedProminent)

                if let fileName = viewModel.importedFileName {
                    Label(fileName, systemImage: "doc.text")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
        }
        .padding()
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 8))
    }
}

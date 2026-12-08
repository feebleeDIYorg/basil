import SwiftUI
import UniformTypeIdentifiers

struct ContentView: View {
    @StateObject private var viewModel = AnalysisViewModel()

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    header

                    ImportPanel(viewModel: viewModel)

                    if viewModel.hasImportedData {
                        AnalysisControls(viewModel: viewModel)
                    }

                    if let result = viewModel.result {
                        AnalysisCharts(result: result, trimmingLabel: viewModel.trimmingPercentLabel)
                        SummaryTable(result: result, trimmingLabel: viewModel.trimmingPercentLabel)
                    } else if !viewModel.hasImportedData {
                        EmptyState()
                    }
                }
                .padding()
                .frame(maxWidth: 1_100, alignment: .leading)
                .frame(maxWidth: .infinity)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Basal")
            .fileImporter(
                isPresented: $viewModel.isImporting,
                allowedContentTypes: [.plainText, .text],
                allowsMultipleSelection: false
            ) { result in
                if case let .success(urls) = result, let url = urls.first {
                    viewModel.importFile(from: url)
                } else if case let .failure(error) = result {
                    viewModel.errorMessage = error.localizedDescription
                }
            }
            .alert("Hinweis", isPresented: Binding(
                get: { viewModel.errorMessage != nil },
                set: { if !$0 { viewModel.errorMessage = nil } }
            )) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(viewModel.errorMessage ?? "")
            }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Insulin-Infusionsmuster Analyse")
                .font(.largeTitle.bold())
            Text("Lokale Auswertung von CamAPS-Textdateien")
                .font(.headline)
                .foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .combine)
    }
}

private struct EmptyState: View {
    var body: some View {
        ContentUnavailableView(
            "Keine Datei geladen",
            systemImage: "doc.text.magnifyingglass",
            description: Text("Importiere eine CamAPS-Textdatei, um die stündliche Basalratenanalyse zu starten.")
        )
        .frame(maxWidth: .infinity)
        .padding(.vertical, 48)
    }
}

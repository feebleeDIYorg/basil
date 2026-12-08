import SwiftUI
import UniformTypeIdentifiers

struct ContentView: View {
    @StateObject private var viewModel = AnalysisViewModel()
    @AppStorage("hasAcknowledgedUsageNotice") private var hasAcknowledgedUsageNotice = false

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
            .navigationTitle("Basil")
            .onOpenURL { url in
                viewModel.importFile(from: url)
            }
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
            .sheet(isPresented: Binding(
                get: { !hasAcknowledgedUsageNotice },
                set: { _ in }
            )) {
                UsageNoticeView {
                    hasAcknowledgedUsageNotice = true
                }
                .interactiveDismissDisabled()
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

private struct UsageNoticeView: View {
    let onAcknowledge: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Label("Bevor du startest", systemImage: "info.circle")
                .font(.title2.bold())

            Text("Basil zeigt eine statistische Auswertung deiner CamAPS-Daten. Die App gibt keine Therapieempfehlung und ist kein Medizinprodukt.")

            Text("Änderungen an Basalraten oder Therapieeinstellungen bitte immer mit deinem Diabetesteam absprechen.")

            Text("Deine Daten bleiben auf diesem Gerät und werden nirgendwohin gesendet.")
                .foregroundStyle(.secondary)

            Spacer()

            Button {
                onAcknowledge()
            } label: {
                Text("Verstanden")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
        }
        .padding(24)
        .presentationDetents([.medium, .large])
    }
}

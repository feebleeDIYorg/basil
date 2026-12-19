import SwiftUI
import UniformTypeIdentifiers

struct ContentView: View {
    @State private var viewModel = AnalysisViewModel()
    @AppStorage("hasAcknowledgedUsageNotice") private var hasAcknowledgedUsageNotice = false
    @AppStorage("summaryStatistic") private var statistic: SummaryStatistic = .median
    @State private var isShowingOptions = false
    @State private var importAfterOptions = false
    @Namespace private var transition

    /// Bei 50 % Trimming immer der Median. Die gemerkte Wahl bleibt erhalten und gilt
    /// wieder, sobald ein anderer Trimming-Anteil eingestellt ist.
    private var shownStatistic: Binding<SummaryStatistic> {
        Binding(
            get: { statistic.resolved(trimming: viewModel.trimming) },
            set: { statistic = $0 }
        )
    }

    var body: some View {
        NavigationStack {
            Group {
                if !viewModel.hasRestoredLastImport {
                    ProgressView()
                } else if viewModel.hasImportedData {
                    AnalysisView(viewModel: viewModel, statistic: shownStatistic) {
                        isShowingOptions = true
                    }
                } else {
                    EmptyStateView {
                        viewModel.isImporting = true
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color(.systemGroupedBackground))
            .overlay {
                if viewModel.isLoading {
                    ProgressView("Datei wird gelesen …")
                        .padding(20)
                        .glassEffect(in: .rect(cornerRadius: 20))
                }
            }
            .navigationTitle("Basil")
            // Mit großem Titel verschiebt sich beim Hochscrollen bis zum Anschlag der obere
            // Rand, an dem die haftende Zeitraum-/Kennzahl-Leiste hängt. Beides schaukelt sich
            // dann gegenseitig auf und die Ansicht zittert. Mit kleinem Titel bleibt der Rand fest.
            .navigationBarTitleDisplayMode(viewModel.hasImportedData ? .inline : .automatic)
            .toolbar {
                if viewModel.hasImportedData {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button {
                            isShowingOptions = true
                        } label: {
                            Label("Optionen", systemImage: "slider.horizontal.3")
                        }
                    }
                    // Das Optionen-Sheet wächst aus diesem Knopf (Liquid-Glass-Übergang).
                    .matchedTransitionSource(id: "options", in: transition)
                    ToolbarItem(placement: .topBarTrailing) {
                        Button {
                            viewModel.isImporting = true
                        } label: {
                            Label("Datei öffnen", systemImage: "doc.badge.plus")
                        }
                    }
                }
            }
            .task {
                await viewModel.restoreLastImport()
            }
            // iPad: CamAPS-Export aus "Dateien" oder einer anderen App aufs Fenster ziehen.
            .dropDestination(for: URL.self) { urls, _ in
                guard let url = urls.first else { return false }
                Task { await viewModel.importFile(from: url) }
                return true
            }
            .onOpenURL { url in
                Task { await viewModel.importFile(from: url) }
            }
            .fileImporter(
                isPresented: $viewModel.isImporting,
                allowedContentTypes: [.plainText, .text],
                allowsMultipleSelection: false
            ) { result in
                if case let .success(urls) = result, let url = urls.first {
                    Task { await viewModel.importFile(from: url) }
                } else if case let .failure(error) = result {
                    viewModel.errorMessage = error.localizedDescription
                }
            }
            .sheet(isPresented: $isShowingOptions, onDismiss: {
                if importAfterOptions {
                    importAfterOptions = false
                    viewModel.isImporting = true
                }
            }) {
                OptionsView(viewModel: viewModel) {
                    importAfterOptions = true
                }
                .navigationTransition(.zoom(sourceID: "options", in: transition))
            }
            .sheet(isPresented: .constant(!hasAcknowledgedUsageNotice)) {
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
}

import SwiftUI
import UniformTypeIdentifiers

struct ContentView: View {
    @StateObject private var viewModel = AnalysisViewModel()
    @AppStorage("hasAcknowledgedUsageNotice") private var hasAcknowledgedUsageNotice = false
    @AppStorage("summaryStatistic") private var statistic: SummaryStatistic = .median
    @State private var isShowingOptions = false
    @State private var importAfterOptions = false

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
                if viewModel.hasImportedData {
                    AnalysisView(viewModel: viewModel, statistic: shownStatistic) {
                        isShowingOptions = true
                    }
                } else {
                    EmptyStateView {
                        viewModel.isImporting = true
                    }
                }
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Basil")
            .toolbar {
                if viewModel.hasImportedData {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button {
                            isShowingOptions = true
                        } label: {
                            Label("Optionen", systemImage: "slider.horizontal.3")
                        }
                    }
                    ToolbarItem(placement: .topBarTrailing) {
                        Button {
                            viewModel.isImporting = true
                        } label: {
                            Label("Datei öffnen", systemImage: "doc.badge.plus")
                        }
                    }
                }
            }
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
            .sheet(isPresented: $isShowingOptions, onDismiss: {
                if importAfterOptions {
                    importAfterOptions = false
                    viewModel.isImporting = true
                }
            }) {
                OptionsView(viewModel: viewModel) {
                    importAfterOptions = true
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
}

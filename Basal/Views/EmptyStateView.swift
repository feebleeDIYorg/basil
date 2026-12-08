import SwiftUI

/// Erster Start ohne Datei.
struct EmptyStateView: View {
    let onImport: () -> Void

    var body: some View {
        VStack {
            ContentUnavailableView {
                Label("Noch keine Daten", systemImage: "doc.text.magnifyingglass")
            } description: {
                Text("Exportiere deine Daten aus CamAPS FX als Textdatei und öffne sie hier. Du kannst die Datei auch aus „Dateien“ oder Mail direkt an Basil teilen.")
            } actions: {
                Button("Datei auswählen", action: onImport)
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
            }

            Text("Deine Daten bleiben auf diesem Gerät.")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .padding(.bottom, 24)
        }
    }
}

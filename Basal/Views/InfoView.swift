import SwiftUI

/// Hinweis zum Einsatz und kurze Erklärung der Berechnung.
struct InfoView: View {
    var body: some View {
        List {
            Section("Hinweis") {
                Text("Basil zeigt eine statistische Auswertung deiner CamAPS-Daten. Die App gibt keine Therapieempfehlung und ist kein Medizinprodukt.")
                Text("Änderungen an Basalraten oder Therapieeinstellungen bitte immer mit deinem Diabetesteam absprechen.")
                Text("Deine Daten bleiben auf diesem Gerät und werden nirgendwohin gesendet.")
            }

            Section("So wird gerechnet") {
                Text("Aus den Infusionsraten der Datei berechnet Basil für jeden Tag und jede Stunde, wie viele Einheiten tatsächlich abgegeben wurden.")
                Text("Für jede Stunde des Tages werden diese Werte über alle Tage im Zeitraum zusammengefasst: Median, 25. und 75. Perzentil, Mittelwert und getrimmter Mittelwert.")
                Text("Beim getrimmten Mittelwert fallen die höchsten und niedrigsten Tage weg, je nach eingestelltem Anteil. 50 % entspricht dem Median. Bei anderen Anteilen kannst du den getrimmten Mittelwert statt des Medians anzeigen.")
                Text("Die Tagessumme ist die Summe der 24 Stundenwerte der gewählten Kennzahl.")
            }
        }
        .navigationTitle("Hinweis & Methodik")
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// Einmaliger Hinweis beim ersten Start.
struct UsageNoticeView: View {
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

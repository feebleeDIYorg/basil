import Foundation

/// Echte CamAPS-Daten liegen nicht im Repo (siehe README, Abschnitt Tests). Die Datei wird
/// nicht ins Test-Bundle kopiert, sondern im Simulator direkt neben dem Quelltext gelesen.
/// Fehlt sie, werden die Tests, die sie brauchen, übersprungen.
enum Fixture {
    static let directory = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent()
        .appendingPathComponent("Fixtures")

    static let url = directory.appendingPathComponent("camaps_fixture.txt")

    static var isAvailable: Bool {
        FileManager.default.fileExists(atPath: url.path)
    }

    static func content() throws -> String {
        try String(contentsOf: url, encoding: .utf8)
    }
}

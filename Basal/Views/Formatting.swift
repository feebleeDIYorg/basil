import Foundation

extension Double {
    /// Insulinmenge mit zwei Nachkommastellen, deutsches Format ("0,85").
    var basalNumber: String {
        formatted(.number.precision(.fractionLength(2)).locale(Locale(identifier: "de_DE")))
    }

    /// Tagessumme mit einer Nachkommastelle ("15,9").
    var dailyTotalNumber: String {
        formatted(.number.precision(.fractionLength(1)).locale(Locale(identifier: "de_DE")))
    }
}

extension Date {
    var shortGermanDate: String {
        formatted(.dateTime.day().month(.abbreviated).locale(Locale(identifier: "de_DE")))
    }

    /// Datum für Dateinamen, z. B. "2026-12-19" (Gerätezeitzone).
    var fileNameDate: String {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = .current
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: self)
    }

    var fullGermanDate: String {
        formatted(.dateTime.day(.twoDigits).month(.twoDigits).year().locale(Locale(identifier: "de_DE")))
    }
}

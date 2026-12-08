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

    var fullGermanDate: String {
        formatted(.dateTime.day(.twoDigits).month(.twoDigits).year().locale(Locale(identifier: "de_DE")))
    }
}

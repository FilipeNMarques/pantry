import Foundation

extension Locale {
    // The words are the app's, so the numbers follow its language and not the device's region: "$95" and "29.4 kg".
    static let app = Locale(identifier: Bundle.main.preferredLocalizations.first ?? "en")
}

extension Double {
    var dollars: String {
        formatted(.currency(code: "USD").precision(.fractionLength(0)).locale(.app))
    }

    func amount(in unit: String) -> String {
        "\(formatted(.number.precision(.fractionLength(0...1)).locale(.app))) \(unit)"
    }
}

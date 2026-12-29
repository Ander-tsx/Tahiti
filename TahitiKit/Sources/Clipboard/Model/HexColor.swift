import SwiftUI

/// Parses #RGB, #RGBA, #RRGGBB and #RRGGBBAA. The hash is required so ordinary numbers are not mistaken for colors.
struct HexColor: Equatable {
    let red: Double
    let green: Double
    let blue: Double
    let opacity: Double

    init?(_ text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.hasPrefix("#"), trimmed.count <= 9 else { return nil }
        var digits = trimmed.dropFirst().compactMap(\.hexDigitValue)
        guard digits.count == trimmed.count - 1 else { return nil }
        if digits.count == 3 || digits.count == 4 { digits = digits.flatMap { [$0, $0] } }
        guard digits.count == 6 || digits.count == 8 else { return nil }
        let channels = stride(from: 0, to: digits.count, by: 2).map { Double(digits[$0] * 16 + digits[$0 + 1]) / 255 }
        red = channels[0]
        green = channels[1]
        blue = channels[2]
        opacity = channels.count == 4 ? channels[3] : 1
    }

    var color: Color {
        Color(red: red, green: green, blue: blue, opacity: opacity)
    }

    var prefersDarkText: Bool {
        opacity > 0.5 && 0.299 * red + 0.587 * green + 0.114 * blue > 0.6
    }
}

import CoreGraphics

/// How the user wants the island to look. Each theme keeps its own values when switching between them.
struct IslandAppearance: Codable, Equatable, Sendable {
    enum Theme: String, Codable, CaseIterable, Sendable {
        case pill, notch
    }

    var theme = Theme.pill
    var pill = PillAppearance()
    var notch = NotchAppearance()
    var showsOutline = true
    var showsShadow = true
}

/// Floats below the top edge.
struct PillAppearance: Codable, Equatable, Sendable {
    static let widthRange: ClosedRange<CGFloat> = 48 ... 220
    static let heightRange: ClosedRange<CGFloat> = 20 ... 36
    static let roundnessRange: ClosedRange<CGFloat> = 0.2 ... 1
    static let offsetRange: ClosedRange<CGFloat> = 0 ... 24
    static let panelRadiusRange: ClosedRange<CGFloat> = 10 ... 44

    var width: CGFloat = 72
    var height: CGFloat = 22
    /// Share of the roundest possible corner.
    var roundness: CGFloat = 1
    /// Extra distance below its resting place in the menu bar.
    var offset: CGFloat = 0
    var panelRadius: CGFloat = 28
}

/// Hangs from the top edge.
struct NotchAppearance: Codable, Equatable, Sendable {
    static let widthRange: ClosedRange<CGFloat> = 80 ... 320
    static let heightRange: ClosedRange<CGFloat> = 20 ... 44
    static let cornerRadiusRange: ClosedRange<CGFloat> = 0 ... 20
    static let flareRange: ClosedRange<CGFloat> = 0 ... 14
    static let panelRadiusRange: ClosedRange<CGFloat> = 10 ... 44

    var width: CGFloat = 180
    var height: CGFloat = 24
    var cornerRadius: CGFloat = 10
    /// Radius of the inverse corners that blend into the top edge.
    var flare: CGFloat = 6
    var panelRadius: CGFloat = 28
}

extension IslandAppearance {
    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        let defaults = IslandAppearance()
        self.init(
            theme: values.value(.theme, default: defaults.theme),
            pill: values.value(.pill, default: defaults.pill),
            notch: values.value(.notch, default: defaults.notch),
            showsOutline: values.value(.showsOutline, default: defaults.showsOutline),
            showsShadow: values.value(.showsShadow, default: defaults.showsShadow)
        )
    }
}

extension PillAppearance {
    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        let defaults = PillAppearance()
        self.init(
            width: values.value(.width, default: defaults.width, in: Self.widthRange),
            height: values.value(.height, default: defaults.height, in: Self.heightRange),
            roundness: values.value(.roundness, default: defaults.roundness, in: Self.roundnessRange),
            offset: values.value(.offset, default: defaults.offset, in: Self.offsetRange),
            panelRadius: values.value(.panelRadius, default: defaults.panelRadius, in: Self.panelRadiusRange)
        )
    }
}

extension NotchAppearance {
    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        let defaults = NotchAppearance()
        self.init(
            width: values.value(.width, default: defaults.width, in: Self.widthRange),
            height: values.value(.height, default: defaults.height, in: Self.heightRange),
            cornerRadius: values.value(.cornerRadius, default: defaults.cornerRadius, in: Self.cornerRadiusRange),
            flare: values.value(.flare, default: defaults.flare, in: Self.flareRange),
            panelRadius: values.value(.panelRadius, default: defaults.panelRadius, in: Self.panelRadiusRange)
        )
    }
}

/// Tolerates missing or unknown values so that settings survive upgrades and downgrades.
extension KeyedDecodingContainer {
    func value<Value: Decodable>(_ key: Key, default fallback: Value) -> Value {
        (try? decode(Value.self, forKey: key)) ?? fallback
    }

    func value<Value: Decodable & Comparable>(
        _ key: Key, default fallback: Value, in range: ClosedRange<Value>
    ) -> Value {
        min(max(value(key, default: fallback), range.lowerBound), range.upperBound)
    }
}

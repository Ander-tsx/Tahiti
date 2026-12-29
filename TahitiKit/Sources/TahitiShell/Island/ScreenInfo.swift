import CoreGraphics

/// The facts about a display that the island depends on, in AppKit screen coordinates.
struct ScreenInfo: Equatable, Sendable {
    var id: CGDirectDisplayID
    var frame: CGRect
    var isBuiltIn = false
    /// Zero while the menu bar is hidden.
    var menuBarHeight: CGFloat = 0
    var safeAreaTop: CGFloat = 0
    /// Widths of the menu bar areas on each side of the notch.
    var leadingAreaWidth: CGFloat?
    var trailingAreaWidth: CGFloat?

    var notch: CGRect? {
        guard safeAreaTop > 0, let leadingAreaWidth, let trailingAreaWidth else { return nil }
        let width = frame.width - leadingAreaWidth - trailingAreaWidth
        guard width > 0 else { return nil }
        return CGRect(
            x: frame.minX + leadingAreaWidth, y: frame.maxY - safeAreaTop, width: width, height: safeAreaTop
        )
    }
}

extension [ScreenInfo] {
    /// The first screen is the one with the menu bar, as in `NSScreen.screens`.
    func preferred(_ preference: DisplayPreference, pointer: CGPoint) -> ScreenInfo? {
        switch preference {
        case .menuBar: first
        case .builtIn: first(where: \.isBuiltIn) ?? first
        case .pointer: first { $0.frame.containsInclusive(pointer) } ?? first
        }
    }
}

extension CGRect {
    /// The pointer rests exactly on `maxY` when it touches the top of a screen.
    func containsInclusive(_ point: CGPoint) -> Bool {
        point.x >= minX && point.x < maxX && point.y >= minY && point.y <= maxY
    }
}

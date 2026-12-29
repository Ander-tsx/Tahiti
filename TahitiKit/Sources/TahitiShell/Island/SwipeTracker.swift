import CoreGraphics

/// Turns one trackpad gesture into at most one step between tabs.
struct SwipeTracker {
    enum Phase {
        case began, changed, ended
    }

    enum Direction {
        case next, previous
    }

    private static let threshold: CGFloat = 36
    private var translation = CGVector.zero
    private var isArmed = false

    mutating func handle(_ phase: Phase, delta: CGVector) -> Direction? {
        switch phase {
        case .began:
            translation = delta
            isArmed = true
            return nil
        case .changed:
            translation.dx += delta.dx
            translation.dy += delta.dy
            guard isArmed, abs(translation.dx) >= Self.threshold else { return nil }
            isArmed = false
            guard abs(translation.dx) > 2 * abs(translation.dy) else { return nil }
            return translation.dx < 0 ? .next : .previous
        case .ended:
            isArmed = false
            return nil
        }
    }
}

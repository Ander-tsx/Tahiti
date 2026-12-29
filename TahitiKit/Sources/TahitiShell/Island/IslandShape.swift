import SwiftUI

/// A rounded rectangle, or a tab hanging from the top edge when it is attached to it.
struct IslandShape: Shape {
    var isAttached: Bool
    var flare: CGFloat
    var cornerRadius: CGFloat

    init(layout: IslandLayout, isAttached: Bool) {
        self.isAttached = isAttached
        flare = layout.flare
        cornerRadius = layout.cornerRadius
    }

    var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(flare, cornerRadius) }
        set {
            flare = newValue.first
            cornerRadius = newValue.second
        }
    }

    func path(in rect: CGRect) -> Path {
        isAttached ? hangingPath(in: rect) : floatingPath(in: rect)
    }

    private func floatingPath(in rect: CGRect) -> Path {
        let corner = SmoothCorner(radius: cornerRadius, available: min(rect.width, rect.height) / 2)
        var path = Path()
        path.move(to: CGPoint(x: rect.midX, y: rect.minY))
        corner.add(to: &path, at: CGPoint(x: rect.minX, y: rect.minY), from: .rightward, to: .downward)
        corner.add(to: &path, at: CGPoint(x: rect.minX, y: rect.maxY), from: .upward, to: .rightward)
        corner.add(to: &path, at: CGPoint(x: rect.maxX, y: rect.maxY), from: .leftward, to: .upward)
        corner.add(to: &path, at: CGPoint(x: rect.maxX, y: rect.minY), from: .downward, to: .leftward)
        path.closeSubpath()
        return path
    }

    private func hangingPath(in rect: CGRect) -> Path {
        let flare = max(0, min(flare, rect.width / 4, rect.height / 2))
        let body = rect.insetBy(dx: flare, dy: 0)
        let corner = SmoothCorner(radius: cornerRadius, available: min(rect.height - flare, body.width / 2))
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addCurve(
            to: CGPoint(x: body.minX, y: rect.minY + flare),
            control1: CGPoint(x: rect.minX + flare * 0.6, y: rect.minY),
            control2: CGPoint(x: body.minX, y: rect.minY + flare * 0.4)
        )
        corner.add(to: &path, at: CGPoint(x: body.minX, y: rect.maxY), from: .upward, to: .rightward)
        corner.add(to: &path, at: CGPoint(x: body.maxX, y: rect.maxY), from: .leftward, to: .upward)
        path.addLine(to: CGPoint(x: body.maxX, y: rect.minY + flare))
        path.addCurve(
            to: CGPoint(x: rect.maxX, y: rect.minY),
            control1: CGPoint(x: body.maxX, y: rect.minY + flare * 0.4),
            control2: CGPoint(x: rect.maxX - flare * 0.6, y: rect.minY)
        )
        path.closeSubpath()
        return path
    }
}

/// Eases into the turn like a system corner when there is room, and becomes a plain arc when there is not.
private struct SmoothCorner {
    private static let preferredReach: CGFloat = 1.25

    /// Distances from the corner to the ends of the curve and to its control points.
    private let end: CGFloat
    private let control: CGFloat

    init(radius: CGFloat, available: CGFloat) {
        let radius = max(0, min(radius, available))
        end = min(radius * Self.preferredReach, available)
        // Keeps the midpoint of the curve where a circular arc of the same radius has it.
        control = (radius * 8 * (1 - 0.5.squareRoot()) - end) / 3
    }

    func add(to path: inout Path, at corner: CGPoint, from start: CGVector, to finish: CGVector) {
        func point(_ direction: CGVector, _ distance: CGFloat) -> CGPoint {
            CGPoint(x: corner.x + direction.dx * distance, y: corner.y + direction.dy * distance)
        }
        path.addLine(to: point(start, end))
        path.addCurve(to: point(finish, end), control1: point(start, control), control2: point(finish, control))
    }
}

private extension CGVector {
    static let leftward = CGVector(dx: -1, dy: 0)
    static let rightward = CGVector(dx: 1, dy: 0)
    static let upward = CGVector(dx: 0, dy: -1)
    static let downward = CGVector(dx: 0, dy: 1)
}

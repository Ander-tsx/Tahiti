import CoreGraphics

/// Decides which part of the island, if any, is under the pointer.
struct IslandHitTester {
    enum Zone: Equatable {
        case outside
        /// Between a floating island and the screen edge: counts as hovering, but clicks pass through.
        case margin
        case surface
    }

    let geometry: IslandGeometry
    let layout: IslandLayout

    func zone(at point: CGPoint) -> Zone {
        let frame = geometry.frame(of: layout)
        guard point.x >= frame.minX, point.x <= frame.maxX, point.y >= frame.minY,
              point.y <= geometry.screen.frame.maxY else { return .outside }
        guard point.y <= frame.maxY else { return .margin }
        // Shapes use a top-left origin, and paths exclude points that lie exactly on the top edge.
        let local = CGPoint(x: point.x - frame.minX, y: max(frame.maxY - point.y, 0.01))
        let shape = IslandShape(layout: layout, isAttached: geometry.isAttached)
        return shape.path(in: CGRect(origin: .zero, size: frame.size)).contains(local) ? .surface : .outside
    }
}

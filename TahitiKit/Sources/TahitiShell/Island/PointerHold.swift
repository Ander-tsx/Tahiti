import CoreGraphics

/// The open island may shrink away from a resting pointer. The area it had still counts as inside until the pointer
/// comes back to the island or leaves that area, so that choosing a shorter tab never closes the island.
struct PointerHold {
    typealias Zone = IslandHitTester.Zone

    private var layout: IslandLayout?

    mutating func shrink(from old: IslandLayout, to new: IslandLayout, geometry: IslandGeometry, pointer: CGPoint) {
        func contains(_ layout: IslandLayout) -> Bool {
            IslandHitTester(geometry: geometry, layout: layout).zone(at: pointer) != .outside
        }
        if layout == nil, contains(old), !contains(new) { layout = old }
    }

    mutating func zone(at point: CGPoint, geometry: IslandGeometry, layout current: IslandLayout) -> Zone {
        let zone = IslandHitTester(geometry: geometry, layout: current).zone(at: point)
        guard zone == .outside, let layout else {
            layout = nil
            return zone
        }
        if IslandHitTester(geometry: geometry, layout: layout).zone(at: point) != .outside { return .margin }
        self.layout = nil
        return .outside
    }
}

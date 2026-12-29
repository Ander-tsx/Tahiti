import SwiftUI
import TahitiUI

extension AnyTransition {
    /// New content settles in just after the surface starts to move, while old content leaves at once.
    static var islandContent: AnyTransition {
        .asymmetric(
            insertion: AnyTransition(IslandContentTransition())
                .animation(.smooth(duration: 0.26).delay(0.07)),
            removal: AnyTransition(IslandContentTransition())
                .animation(.smooth(duration: 0.14))
        )
    }
}

/// Settles just short of full opacity and size. At the exact values SwiftUI drops the layers behind these effects
/// and moves its AppKit views, which makes a search field that already has the keyboard lose it. A blur does the same.
private struct IslandContentTransition: Transition {
    private static let settled = 0.9999
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content, phase: TransitionPhase) -> some View {
        content
            .opacity(phase.isIdentity ? Self.settled : 0)
            .scaleEffect(phase.isIdentity || reduceMotion ? Self.settled : 0.92, anchor: .top)
    }
}

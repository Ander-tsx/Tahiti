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

private struct IslandContentTransition: Transition {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content, phase: TransitionPhase) -> some View {
        let isSettled = phase.isIdentity || reduceMotion
        content
            .opacity(phase.isIdentity ? 1 : 0)
            .scaleEffect(isSettled ? 1 : 0.92, anchor: .top)
            .blur(radius: isSettled ? 0 : 5)
    }
}

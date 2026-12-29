import SwiftUI
import UniformTypeIdentifiers

extension View {
    /// Resting a dragged item here opens what is behind, so that the item can be dropped there.
    func springLoaded(_ action: @escaping () -> Void) -> some View {
        modifier(SpringLoading(action: action))
    }
}

private struct SpringLoading: ViewModifier {
    let action: () -> Void
    @State private var isTargeted = false

    func body(content: Content) -> some View {
        content
            .onDrop(of: [.item, .data], isTargeted: $isTargeted) { _ in false }
            .task(id: isTargeted) {
                guard isTargeted, await (try? Task.sleep(for: .milliseconds(350))) != nil else { return }
                action()
            }
    }
}

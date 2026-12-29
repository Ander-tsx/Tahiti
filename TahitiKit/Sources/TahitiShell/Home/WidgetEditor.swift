import SwiftUI
import TahitiCore
import TahitiUI
import UniformTypeIdentifiers

/// Covers a widget while Home is being edited: drag it, resize it or remove it.
struct WidgetEditor: View {
    /// Visible only to Tahiti, so widgets can't be dropped into other apps.
    fileprivate static let dragType = UTType.plainText

    let home: HomeModule
    let widget: HomeWidget
    let title: String
    @Binding var draggedID: String?

    var body: some View {
        RoundedRectangle(cornerRadius: IslandMetrics.cardRadius, style: .continuous)
            .fill(.black.opacity(0.35))
            .strokeBorder(IslandPalette.accentTint, lineWidth: 1.5)
            .contentShape(.rect)
            .onDrag(beginDragging)
            .onDrop(
                of: [Self.dragType],
                delegate: WidgetDropDelegate(home: home, target: widget.id, draggedID: $draggedID)
            )
            .overlay(alignment: .topLeading) {
                button("Remove from Home", symbolName: "minus") { home.remove(widget.id) }
            }
            .overlay(alignment: .bottomTrailing) {
                if home.sizes(of: widget.id).count > 1 {
                    button("Change Size", symbolName: "arrow.up.left.and.arrow.down.right") { home.resize(widget) }
                }
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel(Text(verbatim: title))
            .accessibilityAction(named: "Move Left") { home.move(widget.id, by: -1) }
            .accessibilityAction(named: "Move Right") { home.move(widget.id, by: 1) }
    }

    private func button(_ title: LocalizedStringKey, symbolName: String, action: @escaping () -> Void) -> some View {
        Button(title, systemImage: symbolName, action: action)
            .buttonStyle(IslandIconButtonStyle(
                size: CGSize(width: 24, height: 24), tint: IslandPalette.primary, background: Color(white: 0.25)
            ))
            .font(.system(size: 10, weight: .bold))
            .help(title)
            .padding(6)
    }

    private func beginDragging() -> NSItemProvider {
        draggedID = widget.id
        Task {
            // SwiftUI doesn't report cancelled drags, but every drag ends when the button is released.
            repeat { try? await Task.sleep(for: .milliseconds(150)) } while NSEvent.pressedMouseButtons & 1 != 0
            draggedID = nil
        }
        let provider = NSItemProvider()
        let identifier = Data(widget.id.utf8)
        provider.registerDataRepresentation(for: Self.dragType, visibility: .ownProcess) { completion in
            completion(identifier, nil)
            return nil
        }
        return provider
    }
}

private struct WidgetDropDelegate: DropDelegate {
    let home: HomeModule
    let target: String
    @Binding var draggedID: String?

    func validateDrop(info _: DropInfo) -> Bool { draggedID != nil }

    func dropEntered(info _: DropInfo) {
        if let draggedID { home.move(draggedID, to: target) }
    }

    func dropUpdated(info _: DropInfo) -> DropProposal? { DropProposal(operation: .move) }

    func performDrop(info _: DropInfo) -> Bool { draggedID != nil }
}

/// The features that can still be added, under the widgets.
struct WidgetShelf: View {
    let home: HomeModule

    var body: some View {
        HStack(spacing: IslandMetrics.spacing) {
            if home.available.isEmpty {
                Text("All your features are here. Turn on more in Settings.")
                    .font(.system(size: 11))
                    .foregroundStyle(IslandPalette.secondary)
                Spacer(minLength: 0)
            } else {
                ScrollView(.horizontal) {
                    HStack(spacing: 6) {
                        ForEach(home.available) { descriptor in
                            Button { home.add(descriptor.id) } label: {
                                HStack(spacing: 5) {
                                    Image(systemName: "plus").foregroundStyle(IslandPalette.accentTint)
                                    Text(verbatim: descriptor.title)
                                }
                            }
                            .help(Text(verbatim: descriptor.summary))
                        }
                    }
                }
                .scrollIndicators(.never)
                .buttonStyle(IslandButtonStyle())
            }
            Button("Done", action: home.stopEditing)
                .buttonStyle(IslandButtonStyle(isProminent: true))
        }
        .frame(height: HomeModule.shelfHeight)
    }
}

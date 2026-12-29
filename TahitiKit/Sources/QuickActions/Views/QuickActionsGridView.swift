import SwiftUI
import TahitiUI
import UniformTypeIdentifiers

struct QuickActionsGridView: View {
    let store: QuickActionsStore
    @State private var draggedID: UUID?
    @State private var isDropTarget = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let columnCount = 6
    private static let columns = Array(repeating: GridItem(.flexible(), spacing: 10), count: columnCount)

    static func height(count: Int) -> CGFloat {
        let rows = CGFloat((count + columnCount - 1) / columnCount)
        return rows * (QuickActionTile.height + 10) - 10
    }

    var body: some View {
        ZStack {
            if let confirmation = store.confirmation {
                QuickActionConfirmation(action: confirmation, confirm: store.confirm, cancel: store.cancelConfirmation)
            } else if store.actions.isEmpty {
                emptyState
            } else {
                grid
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .contentShape(.rect)
        .overlay {
            RoundedRectangle(cornerRadius: IslandMetrics.cardRadius, style: .continuous)
                .strokeBorder(IslandPalette.accentTint, lineWidth: 2)
                .opacity(isDropTarget ? 1 : 0)
                .allowsHitTesting(false)
        }
        .onDrop(of: Self.addableTypes, isTargeted: $isDropTarget, perform: addDropped)
        .animation(reduceMotion ? nil : IslandMotion.content, value: store.confirmation)
        .task { await store.refreshFiles() }
        .onDisappear(perform: store.gridDisappeared)
    }

    private var grid: some View {
        ScrollView {
            LazyVGrid(columns: Self.columns, spacing: 10) {
                ForEach(store.actions) { action in
                    tile(action)
                }
            }
            .animation(reduceMotion ? nil : IslandMotion.content, value: store.actions.map(\.id))
        }
        .scrollIndicators(.never)
        .scrollBounceBehavior(.basedOnSize)
    }

    private func tile(_ action: QuickAction) -> some View {
        QuickActionTile(
            action: action,
            isRunning: store.runningIDs.contains(action.id),
            isMissing: store.missingIDs.contains(action.id),
            run: { store.open(action) }
        )
        .opacity(draggedID == action.id ? 0.4 : 1)
        .onDrag { beginDragging(action) }
        .onDrop(of: [Self.reorderType] + Self.addableTypes, delegate: TileDropDelegate(
            target: action.id, draggedID: $draggedID, isDropTarget: $isDropTarget, move: store.move(_:to:),
            add: addDropped
        ))
        .contextMenu { QuickActionMenu(action: action, store: store) }
        .accessibilityAction(named: "Move Left") { store.move(action.id, by: -1) }
        .accessibilityAction(named: "Move Right") { store.move(action.id, by: 1) }
    }

    private var emptyState: some View {
        VStack(spacing: 10) {
            IslandEmptyState(
                symbolName: "bolt",
                title: "No Quick Actions",
                message: "Drop an app, file or link here, or add shortcuts and commands in Settings."
            )
            HStack(spacing: 8) {
                Button("Restore Defaults", action: store.restoreDefaults)
                Button("Open Settings", action: store.openSettings)
            }
            .buttonStyle(IslandButtonStyle())
        }
        .padding(.vertical, 14)
    }
}

// MARK: - Drag and drop

private extension QuickActionsGridView {
    /// Visible only to Tahiti, so tiles can't be dropped as text into other apps.
    static let reorderType = UTType.plainText
    static let addableTypes = [UTType.fileURL, .url]
    static let dragPin = "quick-actions.drag"

    func beginDragging(_ action: QuickAction) -> NSItemProvider {
        draggedID = action.id
        store.context.island.setPinned(true, by: Self.dragPin)
        Task {
            // SwiftUI doesn't report cancelled drags, but every drag ends when the button is released.
            repeat { try? await Task.sleep(for: .milliseconds(150)) } while NSEvent.pressedMouseButtons & 1 != 0
            draggedID = nil
            store.context.island.setPinned(false, by: Self.dragPin)
        }
        let provider = NSItemProvider()
        let identifier = Data(action.id.uuidString.utf8)
        provider.registerDataRepresentation(for: Self.reorderType, visibility: .ownProcess) { completion in
            completion(identifier, nil)
            return nil
        }
        return provider
    }

    func addDropped(_ providers: [NSItemProvider]) -> Bool {
        guard draggedID == nil else { return false }
        Task {
            var urls: [URL] = []
            for provider in providers {
                if let url = await provider.droppedURL() { urls.append(url) }
            }
            store.add(urls)
        }
        return true
    }
}

/// Reorders tiles, and adds items from elsewhere, which a tile would otherwise keep from the grid behind it.
private struct TileDropDelegate: DropDelegate {
    let target: UUID
    @Binding var draggedID: UUID?
    @Binding var isDropTarget: Bool
    let move: (UUID, UUID) -> Void
    let add: ([NSItemProvider]) -> Bool

    func validateDrop(info: DropInfo) -> Bool {
        draggedID != nil || info.hasItemsConforming(to: QuickActionsGridView.addableTypes)
    }

    func dropEntered(info _: DropInfo) {
        if let draggedID { move(draggedID, target) } else { isDropTarget = true }
    }

    func dropExited(info _: DropInfo) { isDropTarget = false }

    func dropUpdated(info _: DropInfo) -> DropProposal? {
        DropProposal(operation: draggedID == nil ? .copy : .move)
    }

    func performDrop(info: DropInfo) -> Bool {
        isDropTarget = false
        return draggedID != nil || add(info.itemProviders(for: QuickActionsGridView.addableTypes))
    }
}

@MainActor
private extension NSItemProvider {
    func droppedURL() async -> URL? {
        await withCheckedContinuation { continuation in
            _ = loadObject(ofClass: URL.self) { url, _ in continuation.resume(returning: url) }
        }
    }
}

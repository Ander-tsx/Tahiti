import AppKit
import SwiftUI

struct QuickActionMenu: View {
    let action: QuickAction
    let store: QuickActionsStore

    var body: some View {
        if store.runningIDs.contains(action.id) {
            Button("Stop") { store.stop(action.id) }
        } else {
            Button("Run") { store.run(action) }
        }
        if let file = action.target.file, !store.missingIDs.contains(action.id) {
            Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([file.url]) }
        }
        Divider()
        Button("Remove", role: .destructive) { store.delete(action.id) }
    }
}

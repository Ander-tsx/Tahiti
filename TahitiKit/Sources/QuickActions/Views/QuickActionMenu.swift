import AppKit
import SwiftUI

struct QuickActionMenu: View {
    let action: QuickAction
    let store: QuickActionsStore

    var body: some View {
        if store.runningIDs.contains(action.id) {
            Button("Stop") { store.stop(action.id) }
        } else if store.missingIDs.contains(action.id) {
            Button("Choose Again in Settings…", action: store.openSettings)
        } else {
            Button("Run") { store.run(action) }
        }
        if let file = action.target.file, !store.missingIDs.contains(action.id) {
            Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([file.url]) }
        }
        Divider()
        Button("Quick Actions Settings…", action: store.openSettings)
        Button("Remove", role: .destructive) { store.delete(action.id) }
    }
}

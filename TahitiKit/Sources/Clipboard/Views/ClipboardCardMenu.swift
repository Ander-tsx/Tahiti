import AppKit
import SwiftUI

@MainActor
struct ClipboardCardActions {
    let use: (_ asPlainText: Bool) -> Void
    let togglePin: () -> Void
    let delete: () -> Void
    let ignoreSource: () -> Void
    let loadPayload: () async -> ClipboardPayload?
    let dragChanged: (Bool) -> Void
}

struct ClipboardCardMenu: View {
    let item: ClipboardItem
    let actions: ClipboardCardActions

    var body: some View {
        Button("Copy") { actions.use(false) }
        if item.kind == .richText {
            Button("Copy as Plain Text") { actions.use(true) }
        }
        if let link = item.kind == .link ? ClipboardAnalyzer.link(in: item.text) : nil {
            Button("Open Link") { NSWorkspace.shared.open(link) }
        }
        if item.kind == .file {
            Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting(item.fileURLs) }
        }
        Divider()
        Button(item.isPinned ? "Unpin" : "Pin", action: actions.togglePin)
        if item.sourceBundleID != nil {
            Button("Ignore Copies from This App", action: actions.ignoreSource)
        }
        Divider()
        Button("Delete", role: .destructive, action: actions.delete)
    }
}

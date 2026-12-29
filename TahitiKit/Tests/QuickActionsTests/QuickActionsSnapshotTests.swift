@testable import QuickActions
import SwiftUI
import TahitiTestSupport
import TahitiUI
import XCTest

@MainActor
final class QuickActionsSnapshotTests: XCTestCase {
    func testGrid() async throws {
        let harness = try Harness()
        defer { harness.stop() }
        var actions = QuickAction.defaults
        let gone = try harness.makeFile("Report.pages")
        actions.append(QuickAction(target: .command(ShellCommand(script: "make")), customName: "Build", tint: .gray))
        actions.append(QuickAction(target: ActionTarget(url: gone)))
        actions.append(QuickAction(target: .shortcut(name: "Morning Routine"), tint: .purple))
        let site = try XCTUnwrap(URL(string: "https://github.com"))
        actions.append(QuickAction(target: .website(site), tint: .green))
        try FileManager.default.removeItem(at: gone)
        harness.system.delay = .seconds(20)
        let store = harness.makeStore(actions)
        await store.refreshFiles()
        store.run(actions[8])
        try grid(store, "actions-grid")
        let widgets = HStack(alignment: .top, spacing: 12) {
            ForEach(WidgetSize.allCases, id: \.self) { size in
                QuickActionsWidget(store: store, size: size)
                    .frame(width: size.size.width, height: size.size.height)
                    .islandCard()
            }
        }
        try snapshot(widgets, size: CGSize(width: 870, height: 208), name: "widget-actions")
        store.deactivate()
        try settings(QuickActionsSettingsView(store: store), CGSize(width: 520, height: 760), "actions-settings")

        let trash = QuickAction(target: .system(.emptyTrash))
        store.run(trash)
        try grid(store, "actions-confirm")
        try grid(harness.makeStore([]), "actions-empty")
    }

    func testEditor() throws {
        let harness = try Harness()
        defer { harness.stop() }
        harness.system.result = .init(ending: .exited(0), output: "Morning Routine\n")
        let store = harness.makeStore([])
        var command = ActionDraft(kind: .command)
        command.command.script = "cd ~/Projects/site && make deploy"
        command.name = "Deploy"
        command.tint = .orange
        for (draft, name) in [
            (command, "command"), (ActionDraft(kind: .website), "website"), (ActionDraft(kind: .shortcut), "shortcut"),
            (ActionDraft(kind: .application), "app"), (ActionDraft(kind: .system), "system"),
        ] {
            let conflict = name == "command" ? ActionDraft.Problem.shortcutUnavailable : nil
            let editor = ActionEditor(draft: draft, store: store, conflict: conflict)
            try settings(editor, CGSize(width: 460, height: 540), "actions-editor-\(name)")
        }
        try settings(
            SymbolPicker(selection: .constant("star.fill")),
            CGSize(width: 340, height: 360),
            "actions-symbols"
        )
    }

    private func grid(_ store: QuickActionsStore, _ name: String) throws {
        try snapshot(QuickActionsGridView(store: store), size: IslandMetrics.contentSize, name: name)
    }

    private func settings(_ view: some View, _ size: CGSize, _ name: String) throws {
        for scheme in [ColorScheme.dark, .light] {
            try snapshot(
                view.environment(\.colorScheme, scheme), size: size, name: "\(name)-\(scheme)",
                background: Color(nsColor: .windowBackgroundColor)
            )
        }
    }
}

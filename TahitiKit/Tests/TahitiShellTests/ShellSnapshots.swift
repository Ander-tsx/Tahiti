import SwiftUI
import TahitiCore
@testable import TahitiShell
import TahitiTestSupport
import TahitiUI
import XCTest

/// Renders every state for visual review. Does nothing unless TAHITI_SNAPSHOTS is set.
@MainActor
final class ShellSnapshots: XCTestCase {
    private static let samples = [
        ModuleDescriptor(id: "media", title: "Media", symbolName: "music.note"), ModuleDescriptor(
            id: "clipboard",
            title: "Clipboard",
            symbolName: "doc.on.clipboard"
        ),
        ModuleDescriptor(id: "actions", title: "Quick Actions", symbolName: "bolt.fill"), ModuleDescriptor(
            id: "awake",
            title: "Keep Awake",
            symbolName: "cup.and.saucer.fill"
        ),
        ModuleDescriptor(id: "controls", title: "Controls", symbolName: "slider.horizontal.3"), ModuleDescriptor(
            id: "focus",
            title: "Focus",
            symbolName: "timer"
        ),
        ModuleDescriptor(id: "agenda", title: "Agenda", symbolName: "calendar"), ModuleDescriptor(
            id: "mirror",
            title: "Mirror",
            symbolName: "web.camera"
        ), ModuleDescriptor(id: "alerts", title: "Alerts", symbolName: "bell.fill"),
    ]

    override func setUp() async throws {
        try XCTSkipIf(ProcessInfo.processInfo.environment["TAHITI_SNAPSHOTS"] == nil)
    }

    private func makeModel(
        _ screen: ScreenInfo,
        _ appearance: IslandAppearance = .init()
    ) -> (IslandModel, [FakeModule]) {
        let modules = Self.samples.map {
            FakeModule($0.id, title: $0.title, symbolName: $0.symbolName, content: AnyView(SampleContent()))
        }
        let store = makeStore()
        let model = IslandModel(
            registry: ModuleRegistry(modules: modules, store: store), context: makeContext(store: store),
            geometry: IslandGeometry(screen: screen, appearance: appearance)
        )
        return (model, modules)
    }

    private func render(_ model: IslandModel, _ name: String) throws {
        let style = model.geometry.hasCameraHousing ? "housing" : model.geometry.isAttached ? "notch" : "pill"
        let view = IslandRootView(model: model).background(alignment: .top) { SampleDesktop(geometry: model.geometry) }
        try snapshot(view, size: model.geometry.windowFrame.size, name: "\(style)-\(name)")
    }

    func testIslandStates() throws {
        for (screen, theme) in [(ScreenInfo.notched, IslandAppearance.Theme.pill), (.plain, .pill), (.plain, .notch)] {
            let (model, modules) = makeModel(screen, IslandAppearance(theme: theme))
            try render(model, "idle")
            modules[5].liveActivity = LiveActivity(priority: .ongoing) {
                Image(systemName: "timer").foregroundStyle(IslandPalette.warm)
            } trailing: {
                Text(verbatim: "24:59").monospacedDigit().foregroundStyle(IslandPalette.warm)
            }
            try render(model, "activity")
            model.context.notices.post(Notice(
                symbolName: "speaker.wave.2.fill", title: "Volume", detail: "62%", level: 0.62, replacementKey: "volume"
            ))
            try render(model, "notice-level")
            model.context.island.expand()
            try render(model, "expanded-toast")
            model.context.island.collapse()
            model.context.notices.dismiss()
            model.context.notices.post(Notice(
                symbolName: "battery.25percent", title: "Low Battery", detail: "20% remaining", tint: .red
            ))
            try render(model, "notice-detail")
            model.context.notices.dismiss()
            model.context.notices.post(Notice(
                symbolName: "calendar", title: "Quarterly planning with the whole design team in the big room"
            ))
            try render(model, "notice-long")
            model.context.notices.dismiss()
            model.context.island.expand(moduleID: "actions")
            try render(model, "expanded")
            Self.samples.forEach { model.registry.setEnabled(false, id: $0.id) }
            try render(model, "expanded-empty")
        }
    }

    func testWindows() throws {
        let (model, _) = makeModel(.plain)
        model.registry.setEnabled(false, id: "mirror")
        let settings = SettingsModel(
            registry: model.registry, preferences: ShellPreferences(store: makeStore()),
            loginItem: LoginItem(service: FakeLoginItemService())
        )
        for dark in [false, true] {
            let suffix = dark ? "dark" : "light"
            func render(_ view: some View, _ size: CGSize, _ name: String) throws {
                let themed = view
                    .frame(width: size.width, height: size.height)
                    .background(Color(nsColor: .windowBackgroundColor))
                    .environment(\.colorScheme, dark ? .dark : .light)
                try snapshot(themed, size: size, name: "\(name)-\(suffix)", background: dark ? .black : .white)
            }
            let page = CGSize(width: 520, height: 560)
            try render(WelcomeView(model: settings) {}, WelcomeView.size, "welcome")
            try render(GeneralSettingsView(model: settings), CGSize(width: 520, height: 700), "general")
            for theme in IslandAppearance.Theme.allCases {
                settings.preferences.settings.appearance.theme = theme
                let view = AppearanceSettingsView(preferences: settings.preferences, hasCameraHousing: theme == .notch)
                try render(view, CGSize(width: 520, height: 640), "appearance-\(theme)")
            }
            try render(ModulesSettingsView(registry: model.registry), page, "modules")
            try render(AboutView(), page, "about")
            for selection in [SettingsPage.modules, .module("mirror")] {
                settings.page = selection
                let name = selection == .modules ? "settings" : "settings-disabled"
                try render(SettingsView(model: settings), CGSize(width: 720, height: 520), name)
            }
        }
    }
}

private struct SampleContent: View {
    var body: some View {
        HStack(spacing: IslandMetrics.spacing) {
            ForEach(0 ..< 3, id: \.self) { _ in Color.clear.islandCard() }
        }
    }
}

private struct SampleDesktop: View {
    let geometry: IslandGeometry

    var body: some View {
        ZStack(alignment: .top) {
            LinearGradient(colors: [.blue, .teal, .orange], startPoint: .topLeading, endPoint: .bottomTrailing)
            Color.white.opacity(0.35).frame(height: geometry.screen.menuBarHeight)
        }
    }
}

import Observation
import SwiftUI
import TahitiCore
@testable import TahitiShell
import TahitiTestSupport
import TahitiUI

@MainActor
@Observable
final class FakeModule: IslandModule {
    let descriptor: ModuleDescriptor
    var liveActivity: LiveActivity?
    var widgetSizes: [WidgetSize] = []
    var contentHeight = IslandMetrics.contentSize.height
    @ObservationIgnored private(set) var activations = 0
    @ObservationIgnored private(set) var deactivations = 0
    @ObservationIgnored private let content: AnyView

    init(
        _ id: String, title: String? = nil, symbolName: String = "star.fill",
        liveActivity: LiveActivity? = nil, content: AnyView = AnyView(Color.clear)
    ) {
        descriptor = ModuleDescriptor(id: id, title: title ?? id.capitalized, symbolName: symbolName)
        self.liveActivity = liveActivity
        self.content = content
    }

    func activate() { activations += 1 }
    func deactivate() { deactivations += 1 }
    func makeContentView() -> AnyView { content }
    func makeWidget(_: WidgetSize) -> AnyView {
        AnyView(WidgetMessage(symbolName: descriptor.symbolName, title: "\(descriptor.title)"))
    }

    func makeSettingsView() -> AnyView? {
        AnyView(Form { Section("Sample") { Text(verbatim: descriptor.title) } }.formStyle(.grouped))
    }
}

@MainActor
extension LiveActivity {
    static func text(_ text: String, priority: Priority) -> LiveActivity {
        LiveActivity(priority: priority) { Text(verbatim: text) } trailing: { Text(verbatim: text) }
    }
}

final class FakeLoginItemService: LoginItemService {
    struct Failure: Error {}

    var status = LoginItemStatus.disabled
    var statusAfterRegistering = LoginItemStatus.enabled
    var failsToRegister = false

    func register() throws {
        status = statusAfterRegistering
        if failsToRegister { throw Failure() }
    }

    func unregister() throws { status = .disabled }
    func openSystemSettings() {}
}

@MainActor
func makeStore() -> PreferencesStore {
    PreferencesStore(defaults: MemoryDefaults())
}

@MainActor
func makeContext(store: PreferencesStore) -> ModuleContext {
    ModuleContext(
        preferences: store, notices: NoticeCenter(), hotKeys: HotKeyCenter(), island: IslandState(),
        storageDirectory: FileManager.default.temporaryDirectory
    )
}

extension ScreenInfo {
    static let plain = ScreenInfo(
        id: 1, frame: CGRect(x: 0, y: 0, width: 1440, height: 900), isBuiltIn: true, menuBarHeight: 24
    )
    static let notched = ScreenInfo(
        id: 2, frame: CGRect(x: 0, y: 0, width: 1512, height: 982), isBuiltIn: true, menuBarHeight: 37,
        safeAreaTop: 32, leadingAreaWidth: 663, trailingAreaWidth: 664
    )
}

@MainActor
@Observable
final class FakeUpdater: AppUpdater {
    var availableVersion: String?
    var checksAutomatically = true
    var installsAutomatically = false
    @ObservationIgnored private(set) var checks = 0

    func start() {}
    func check() { checks += 1 }
}

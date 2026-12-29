import Foundation
import TahitiCore

/// Shared services handed to every module.
@MainActor
public struct ModuleContext {
    public let preferences: PreferencesStore
    public let notices: NoticeCenter
    public let hotKeys: HotKeyCenter
    public let island: IslandState
    /// Existing directory for module files, such as clipboard history.
    public let storageDirectory: URL

    public init(
        preferences: PreferencesStore,
        notices: NoticeCenter,
        hotKeys: HotKeyCenter,
        island: IslandState,
        storageDirectory: URL
    ) {
        self.preferences = preferences
        self.notices = notices
        self.hotKeys = hotKeys
        self.island = island
        self.storageDirectory = storageDirectory
    }
}

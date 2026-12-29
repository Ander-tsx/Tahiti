import Agenda
import Alerts
import AppKit
import Clipboard
import Controls
import Converter
import Focus
import KeepAwake
import Media
import Mirror
import Notes
import QuickActions
import SystemMonitor
import TahitiCore
import TahitiShell
import TahitiUI
import Teleprompter

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private lazy var shell = makeShell()

    func applicationDidFinishLaunching(_: Notification) {
        shell.start()
    }

    func applicationWillTerminate(_: Notification) {
        shell.stop()
    }

    func applicationShouldHandleReopen(_: NSApplication, hasVisibleWindows _: Bool) -> Bool {
        shell.showSettings()
        return false
    }

    private func makeShell() -> ShellController {
        let storage = URL.applicationSupportDirectory.appending(path: "Tahiti", directoryHint: .isDirectory)
        try? FileManager.default.createDirectory(at: storage, withIntermediateDirectories: true)
        let context = ModuleContext(
            preferences: PreferencesStore(),
            notices: NoticeCenter(),
            hotKeys: HotKeyCenter(),
            island: IslandState(),
            storageDirectory: storage
        )
        return ShellController(context: context, updater: SparkleUpdater(), modules: [
            MediaModule(context: context),
            ClipboardModule(context: context),
            QuickActionsModule(context: context),
            KeepAwakeModule(context: context),
            ControlsModule(context: context),
            FocusModule(context: context),
            AgendaModule(context: context),
            MirrorModule(context: context),
            AlertsModule(context: context),
            TeleprompterModule(context: context),
            ConverterModule(context: context),
            SystemMonitorModule(context: context),
            NotesModule(context: context),
        ])
    }
}

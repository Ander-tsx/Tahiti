import AppKit
import Observation
import TahitiUI
import UniformTypeIdentifiers

@MainActor
@Observable
final class TeleprompterController {
    enum Phase: Equatable {
        case editing
        case countdown(Int)
        case running, paused
    }

    static let moduleID = "teleprompter"
    private static let settingsKey = "teleprompter.settings"
    private static let shortcutID = "teleprompter.toggle"
    private static let pinID = "teleprompter.reading"

    private(set) var scripts: [Script] = []
    private(set) var phase = Phase.editing
    /// Part of the script already read, from 0 to 1.
    private(set) var progress = 0.0
    /// Grows each time the text has to jump back to its beginning.
    private(set) var restartCount = 0
    private(set) var isShortcutAvailable = true
    var selectedID: Script.ID? {
        didSet { if selectedID != oldValue, phase != .editing { stop() } }
    }

    var settings: TeleprompterSettings {
        didSet {
            guard settings != oldValue else { return }
            context.preferences.save(settings, for: Self.settingsKey)
            if settings.shortcut != oldValue.shortcut { registerShortcut() }
        }
    }

    @ObservationIgnored private let context: ModuleContext
    @ObservationIgnored private let store: ScriptStore
    @ObservationIgnored private let countdownStep: Duration
    @ObservationIgnored private var countdown: Task<Void, Never>?
    @ObservationIgnored private var displayActivity: (any NSObjectProtocol)?
    @ObservationIgnored private var isActive = false

    init(context: ModuleContext, countdownStep: Duration = .seconds(1), saveDelay: Duration = .milliseconds(600)) {
        self.context = context
        self.countdownStep = countdownStep
        store = ScriptStore(directory: context.storageDirectory, saveDelay: saveDelay)
        settings = context.preferences.load(for: Self.settingsKey) ?? TeleprompterSettings()
    }

    var selected: Script? { scripts.first { $0.id == selectedID } }
    var canStart: Bool { selected?.title != nil }
    var isRunning: Bool { phase == .running }

    var timeLeft: TimeInterval {
        (selected?.readingTime(wordsPerMinute: settings.speed) ?? 0) * (1 - progress)
    }

    /// The editor follows the script. Reading keeps the text close to the camera.
    var contentHeight: CGFloat {
        guard phase == .editing else { return IslandMetrics.contentSize.height }
        guard let selected else { return IslandMetrics.promptHeight }
        let width = IslandMetrics.contentSize.width - TeleprompterView.listWidth - IslandMetrics.spacing - 22
        // Margins of the text, the button under it and the space around them.
        let text = TextHeight.of(selected.text, width: width, fontSize: 13) + 16 + 34 + 14
        return min(max(IslandMetrics.contentSize.height, text), 280)
    }

    func summary(of script: Script) -> String {
        let time = Duration.seconds(script.readingTime(wordsPerMinute: settings.speed))
        return String(localized: "\(script.wordCount) words, \(time.formatted(.time(pattern: .minuteSecond)))")
    }

    func activate() {
        isActive = true
        scripts = store.load()
        selectedID = scripts.first?.id
        registerShortcut()
    }

    func deactivate() {
        isActive = false
        stop()
        store.flush()
        context.hotKeys.unregister(id: Self.shortcutID)
    }

    // MARK: Scripts

    @discardableResult
    func addScript(_ text: String = "") -> Script {
        let script = Script(text: text)
        scripts.insert(script, at: 0)
        selectedID = script.id
        store.scheduleSave(scripts)
        return script
    }

    func edit(_ text: String) {
        guard let index = scripts.firstIndex(where: { $0.id == selectedID }),
              scripts[index].text != text else { return }
        scripts[index].text = text
        store.scheduleSave(scripts)
    }

    func delete(_ id: Script.ID) {
        guard let index = scripts.firstIndex(where: { $0.id == id }) else { return }
        scripts.remove(at: index)
        if selectedID == id { selectedID = scripts.isEmpty ? nil : scripts[min(index, scripts.count - 1)].id }
        store.scheduleSave(scripts)
    }

    func open(_ url: URL) {
        guard let text = try? ScriptFile.text(of: url), !text.isEmpty else {
            context.notices.post(Notice(
                symbolName: "exclamationmark.triangle.fill", title: String(localized: "That file has no text to read"),
                tint: .orange
            ))
            return
        }
        addScript(text)
    }

    func chooseFile() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = ScriptFile.extensions.compactMap { UTType(filenameExtension: $0) }
        // The island floats above every window, so it steps aside for the panel.
        context.island.collapse()
        NSApp.activate(ignoringOtherApps: true)
        panel.begin { [weak self] response in
            guard let self else { return }
            if response == .OK, let url = panel.url { open(url) }
            context.island.expand(moduleID: Self.moduleID)
        }
    }

    // MARK: Reading

    func start() {
        guard canStart else { return }
        restart()
        resume(countingDown: settings.countsDown)
    }

    /// Starts from Home.
    func present() {
        context.island.selectedModuleID = Self.moduleID
        start()
    }

    func toggle() {
        switch phase {
        case .editing: start()
        case .paused:
            if progress >= 1 { restart() }
            resume(countingDown: false)
        case .running, .countdown: pause()
        }
    }

    func pause() {
        guard phase != .editing else { return }
        countdown?.cancel()
        phase = .paused
        hold(false)
    }

    func stop() {
        pause()
        phase = .editing
        progress = 0
    }

    func restart() {
        progress = 0
        restartCount += 1
    }

    func moved(to progress: Double) {
        self.progress = progress
        if progress >= 1, isRunning { pause() }
    }

    func changeSpeed(by steps: Int) {
        let range = TeleprompterSettings.speeds
        settings.speed = min(
            max(settings.speed + steps * TeleprompterSettings.speedStep, range.lowerBound),
            range.upperBound
        )
    }

    func changeFontSize(by steps: Double) {
        let range = TeleprompterSettings.fontSizes
        settings.fontSize = min(
            max(settings.fontSize + steps * TeleprompterSettings.fontStep, range.lowerBound),
            range.upperBound
        )
    }

    private func resume(countingDown: Bool) {
        hold(true)
        guard countingDown else {
            phase = .running
            return
        }
        phase = .countdown(3)
        countdown = Task { [weak self, countdownStep] in
            for number in [2, 1, 0] {
                try? await Task.sleep(for: countdownStep)
                guard !Task.isCancelled, let self else { return }
                phase = number > 0 ? .countdown(number) : .running
            }
        }
    }

    /// While reading, the island stays open next to the call or recording, and the screen stays lit.
    private func hold(_ isHeld: Bool) {
        context.island.setPinned(isHeld, by: Self.pinID)
        context.island.ignoresOutsideClicks = isHeld
        if isHeld, displayActivity == nil {
            displayActivity = ProcessInfo.processInfo.beginActivity(
                options: [.userInitiated, .idleDisplaySleepDisabled], reason: "Teleprompter"
            )
        } else if !isHeld, let displayActivity {
            ProcessInfo.processInfo.endActivity(displayActivity)
            self.displayActivity = nil
        }
    }

    private func registerShortcut() {
        guard isActive, let shortcut = settings.shortcut else {
            context.hotKeys.unregister(id: Self.shortcutID)
            isShortcutAvailable = true
            return
        }
        isShortcutAvailable = context.hotKeys.register(shortcut, id: Self.shortcutID) { [weak self] in
            self?.shortcutPressed()
        }
    }

    private func shortcutPressed() {
        let isVisible = context.island.isExpanded && context.island.selectedModuleID == Self.moduleID
        if !isVisible { context.island.expand(moduleID: Self.moduleID) }
        toggle()
    }
}

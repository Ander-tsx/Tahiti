import AppKit
import SwiftUI

/// Records a shortcut while its window is key. Escape cancels and Delete clears.
public struct HotKeyRecorder: View {
    @Binding private var combo: KeyCombo?
    @State private var recording = HotKeyRecording()
    @Environment(\.hotKeys) private var hotKeys

    public init(combo: Binding<KeyCombo?>) {
        _combo = combo
    }

    public var body: some View {
        HStack(spacing: 4) {
            Button(action: toggle) {
                Text(verbatim: label)
                    .monospacedDigit()
                    .foregroundStyle(recording.isActive ? Color.accentColor : .primary)
                    .frame(minWidth: 96)
            }
            if combo != nil, !recording.isActive {
                Button("Clear shortcut", systemImage: "xmark.circle.fill") { combo = nil }
                    .labelStyle(.iconOnly)
                    .buttonStyle(.plain)
                    .foregroundStyle(.secondary)
            }
        }
        .onDisappear(perform: recording.stop)
    }

    private var label: String {
        if recording.isActive { return String(localized: "Type shortcut…") }
        return combo?.displayString ?? String(localized: "Record")
    }

    private func toggle() {
        if recording.isActive {
            recording.stop()
        } else {
            recording.start(suspending: hotKeys) { combo = $0 }
        }
    }
}

/// Takes over the keyboard until a shortcut is typed, the window loses focus or another recording starts.
@MainActor
@Observable
final class HotKeyRecording {
    private weak static var current: HotKeyRecording?

    private(set) var isActive = false
    @ObservationIgnored private var monitor: Any?
    @ObservationIgnored private var focusObserver: NSObjectProtocol?
    @ObservationIgnored private var hotKeys: HotKeyCenter?
    @ObservationIgnored private var onRecord: (KeyCombo?) -> Void = { _ in }

    func start(suspending hotKeys: HotKeyCenter?, onRecord: @escaping (KeyCombo?) -> Void) {
        Self.current?.stop()
        Self.current = self
        self.hotKeys = hotKeys
        self.onRecord = onRecord
        hotKeys?.suspend()
        isActive = true
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self else { return event }
            handle(event)
            return nil
        }
        focusObserver = NotificationCenter.default.addObserver(
            forName: NSWindow.didResignKeyNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.stop() }
        }
    }

    func stop() {
        guard isActive else { return }
        if let monitor { NSEvent.removeMonitor(monitor) }
        if let focusObserver { NotificationCenter.default.removeObserver(focusObserver) }
        monitor = nil
        focusObserver = nil
        onRecord = { _ in }
        hotKeys?.resume()
        hotKeys = nil
        isActive = false
    }

    func handle(_ event: NSEvent) {
        let hasModifiers = !event.modifierFlags.isDisjoint(with: [.command, .option, .control])
        switch event.keyCode {
        case 53 where !hasModifiers: stop()
        case 51 where !hasModifiers: finish(nil)
        default:
            guard let recorded = KeyCombo(event: event) else { return NSSound.beep() }
            finish(recorded)
        }
    }

    /// Shortcuts resume first, so that the new one is registered normally and conflicts are noticed.
    private func finish(_ combo: KeyCombo?) {
        let onRecord = onRecord
        stop()
        onRecord(combo)
    }
}

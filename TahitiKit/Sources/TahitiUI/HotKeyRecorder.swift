import AppKit
import SwiftUI

/// Records a shortcut while its window is key. Escape cancels and Delete clears.
public struct HotKeyRecorder: View {
    @Binding private var combo: KeyCombo?
    @State private var isRecording = false
    @State private var monitor: Any?

    public init(combo: Binding<KeyCombo?>) {
        _combo = combo
    }

    public var body: some View {
        HStack(spacing: 4) {
            Button {
                isRecording ? stop() : start()
            } label: {
                Text(verbatim: label)
                    .monospacedDigit()
                    .foregroundStyle(isRecording ? Color.accentColor : .primary)
                    .frame(minWidth: 96)
            }
            if combo != nil, !isRecording {
                Button("Clear shortcut", systemImage: "xmark.circle.fill") { combo = nil }
                    .labelStyle(.iconOnly)
                    .buttonStyle(.plain)
                    .foregroundStyle(.secondary)
            }
        }
        .onDisappear(perform: stop)
    }

    private var label: String {
        if isRecording { return String(localized: "Type shortcut…") }
        return combo?.displayString ?? String(localized: "Record")
    }

    private func start() {
        isRecording = true
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            handle(event)
            return nil
        }
    }

    private func handle(_ event: NSEvent) {
        let hasModifiers = !event.modifierFlags.isDisjoint(with: [.command, .option, .control])
        switch event.keyCode {
        case 53 where !hasModifiers:
            stop()
        case 51 where !hasModifiers:
            combo = nil
            stop()
        default:
            guard let recorded = KeyCombo(event: event) else { return NSSound.beep() }
            combo = recorded
            stop()
        }
    }

    private func stop() {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        isRecording = false
    }
}

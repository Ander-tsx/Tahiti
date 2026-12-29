import SwiftUI
import TahitiUI

struct ClipboardSettingsView: View {
    @Bindable var store: ClipboardStore

    var body: some View {
        Form {
            generalSection
            historySection
            storageSection
            ClipboardIgnoredAppsSection(store: store)
            pasteSection
        }
        .formStyle(.grouped)
        .onAppear(perform: store.refreshPastePermission)
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            store.refreshPastePermission()
        }
    }

    private var generalSection: some View {
        Section {
            Toggle("Save what I copy", isOn: Binding(
                get: { !store.settings.isPaused },
                set: { store.settings.isPaused = !$0 }
            ))
            LabeledContent("Open clipboard") {
                HotKeyRecorder(combo: $store.settings.shortcut)
            }
            if store.isShortcutUnavailable {
                SettingsWarning("This shortcut is already in use. Record a different one.")
            }
            if store.isAccessDenied {
                SettingsWarning("macOS is blocking clipboard access for Tahiti.")
                Button("Open System Settings") { NSWorkspace.shared.open(SystemSettingsLink.pasteboard) }
            }
            Toggle("Include copies from my other devices", isOn: $store.settings.includesOtherDevices)
        } footer: {
            SettingsFooter(
                "Copies made on a nearby iPhone, iPad or Mac are downloaded as soon as they arrive."
            )
        }
    }

    private var historySection: some View {
        Section("History") {
            Picker("Keep up to", selection: $store.settings.maximumItems) {
                ForEach(ClipboardSettings.itemOptions, id: \.self) { Text("\($0) items").tag($0) }
            }
            Picker("Remove after", selection: $store.settings.retention) {
                Text("1 day").tag(ClipboardSettings.Retention.day)
                Text("1 week").tag(ClipboardSettings.Retention.week)
                Text("1 month").tag(ClipboardSettings.Retention.month)
                Text("Never").tag(ClipboardSettings.Retention.forever)
            }
            Picker("Maximum size", selection: $store.settings.maximumMegabytes) {
                ForEach(ClipboardSettings.megabyteOptions, id: \.self) { megabytes in
                    Text(Int64(megabytes) * 1_000_000, format: .byteCount(style: .file)).tag(megabytes)
                }
            }
            LabeledContent("Saved items") {
                HStack {
                    Text(store.items.count, format: .number)
                    Menu("Clear") {
                        Button("Clear All Except Pinned") { store.clear(includingPinned: false) }
                        Button("Clear Everything", role: .destructive) { store.clear(includingPinned: true) }
                    }
                    .fixedSize()
                    .disabled(store.items.isEmpty)
                }
            }
        }
    }

    private var storageSection: some View {
        Section {
            Toggle("Keep history on this Mac", isOn: $store.settings.keepsHistoryOnDisk)
            Toggle("Clear history on quit", isOn: $store.settings.clearsOnQuit)
            if store.hasStorageFailure {
                SettingsWarning("History couldn’t be saved. Check that your disk has free space.")
            }
        } header: {
            Text("Privacy")
        } footer: {
            VStack(alignment: .leading, spacing: 6) {
                SettingsFooter("""
                History is stored unencrypted in your user folder. Other users can’t open it and it is left out of \
                backups, but apps you run could read it. Turn off “Keep history on this Mac” to hold it in memory only.
                """)
                SettingsFooter("""
                Clearing on quit also happens when you turn off the clipboard module. Pinned items are kept. \
                Content that apps mark as confidential, such as passwords, is never saved.
                """)
            }
        }
    }

    private var pasteSection: some View {
        Section {
            Toggle("Paste directly into the app I’m using", isOn: $store.settings.pastesDirectly)
            if store.settings.pastesDirectly, !store.canPaste {
                SettingsWarning("Accessibility access is needed. Until then, items are only copied.")
                Button("Open System Settings") { NSWorkspace.shared.open(SystemSettingsLink.accessibility) }
            }
        } header: {
            Text("Pasting")
        } footer: {
            SettingsFooter("""
            Choosing an item copies it. With this on, Tahiti also presses ⌘V for you, which macOS only allows with \
            Accessibility access.
            """)
        }
    }
}

struct SettingsFooter: View {
    private let message: LocalizedStringKey

    init(_ message: LocalizedStringKey) {
        self.message = message
    }

    var body: some View {
        Text(message)
            .font(.callout)
            .foregroundStyle(.secondary)
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct SettingsWarning: View {
    private let message: LocalizedStringKey

    init(_ message: LocalizedStringKey) {
        self.message = message
    }

    var body: some View {
        Label {
            Text(message)
        } icon: {
            Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange)
        }
        .font(.callout)
    }
}

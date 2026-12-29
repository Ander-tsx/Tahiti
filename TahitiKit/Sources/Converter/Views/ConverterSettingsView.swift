import AppKit
import SwiftUI
import TahitiUI

struct ConverterSettingsView: View {
    private static let installCommand = "brew install ffmpeg"
    @Bindable var controller: ConverterController

    var body: some View {
        Form {
            Section {
                Toggle(isOn: $controller.settings.opensForFiles) {
                    Text("Open when dragging files to the island")
                    Text("Drop them to load them. The other features stay available in their tabs.")
                }
                Picker("Quality", selection: $controller.settings.quality) {
                    ForEach(Quality.allCases, id: \.self) { Text(verbatim: $0.title).tag($0) }
                }
            } footer: {
                Text("Everything is converted on your Mac. Original files are never changed.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            Section {
                if let ffmpeg = controller.ffmpeg {
                    LabeledContent {
                        Text(verbatim: ffmpeg.url.path)
                            .textSelection(.enabled)
                    } label: {
                        Label("ffmpeg found", systemImage: "checkmark.circle.fill")
                    }
                } else {
                    LabeledContent {
                        Button("Copy Command") {
                            NSPasteboard.general.clearContents()
                            NSPasteboard.general.setString(Self.installCommand, forType: .string)
                        }
                        Button("Check Again") { Task { await controller.findFFmpeg() } }
                    } label: {
                        Text("ffmpeg is not installed")
                        Text(verbatim: Self.installCommand)
                            .monospaced()
                    }
                }
            } header: {
                Text("More Formats")
            } footer: {
                Text(
                    "macOS cannot create MP3, WebP, OGG, Opus, WebM or MKV files. The free tool ffmpeg adds them."
                )
                .font(.footnote)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .formStyle(.grouped)
    }
}

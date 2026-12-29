import SwiftUI
import TahitiUI

struct TeleprompterView: View {
    let controller: TeleprompterController

    var body: some View {
        ZStack {
            if controller.phase == .editing {
                ScriptEditor(controller: controller)
                    .transition(.opacity)
            } else if let script = controller.selected {
                ReadingView(controller: controller, script: script)
                    .transition(.opacity)
            }
        }
        .frame(width: IslandMetrics.contentSize.width, height: IslandMetrics.contentSize.height)
        .animation(IslandMotion.content, value: controller.phase == .editing)
        .dropDestination(for: URL.self) { urls, _ in
            guard let url = urls.first(where: \.isFileURL) else { return false }
            controller.open(url)
            return true
        }
        .onDisappear(perform: controller.pause)
    }
}

private struct ScriptEditor: View {
    let controller: TeleprompterController

    var body: some View {
        if controller.scripts.isEmpty {
            VStack(spacing: 0) {
                IslandEmptyState(
                    symbolName: "text.viewfinder",
                    title: "No scripts yet",
                    message: "Write one or open a document. It scrolls here, close to the camera."
                )
                HStack(spacing: 8) {
                    Button("New Script") { controller.addScript() }
                        .buttonStyle(IslandButtonStyle(isProminent: true))
                    Button("Open File…", action: controller.chooseFile)
                        .buttonStyle(IslandButtonStyle())
                }
                .padding(.bottom, 26)
            }
        } else {
            HStack(spacing: IslandMetrics.spacing) {
                ScriptList(controller: controller)
                    .frame(width: 164)
                ScriptPage(controller: controller)
            }
            .padding(.top, 6)
            .padding(.bottom, 8)
        }
    }
}

private struct ScriptList: View {
    let controller: TeleprompterController

    var body: some View {
        VStack(spacing: 6) {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 2) {
                    ForEach(controller.scripts) { ScriptRow(controller: controller, script: $0) }
                }
            }
            HStack(spacing: 2) {
                Button("New Script", systemImage: "plus") { controller.addScript() }
                    .help("New Script")
                Button("Open File…", systemImage: "doc.badge.plus", action: controller.chooseFile)
                    .help("Open File…")
                Spacer()
            }
            .buttonStyle(IslandIconButtonStyle())
        }
    }
}

private struct ScriptRow: View {
    let controller: TeleprompterController
    let script: Script
    @State private var isHovered = false

    var body: some View {
        let isSelected = script.id == controller.selectedID
        Button {
            controller.selectedID = script.id
        } label: {
            Text(script.title ?? String(localized: "New Script"))
                .font(.system(size: 12, weight: isSelected ? .semibold : .regular))
                .foregroundStyle(isSelected ? IslandPalette.primary : IslandPalette.secondary)
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.leading, 9)
                .padding(.trailing, 28)
                .frame(height: 28)
                .background(
                    isSelected ? IslandPalette.fillHover : isHovered ? IslandPalette.fill : .clear,
                    in: .rect(cornerRadius: IslandMetrics.controlRadius, style: .continuous)
                )
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .overlay(alignment: .trailing) {
            if isHovered {
                Button("Delete", systemImage: "trash") { controller.delete(script.id) }
                    .buttonStyle(IslandIconButtonStyle(size: CGSize(width: 26, height: 26)))
                    .font(.system(size: 11))
                    .help("Delete")
            }
        }
        .onHover { isHovered = $0 }
        .contextMenu { Button("Delete") { controller.delete(script.id) } }
    }
}

private struct ScriptPage: View {
    let controller: TeleprompterController

    var body: some View {
        VStack(spacing: 8) {
            TextEditor(text: Binding(get: { controller.selected?.text ?? "" }, set: { controller.edit($0) }))
                .font(.system(size: 13))
                .foregroundStyle(IslandPalette.primary)
                .scrollContentBackground(.hidden)
                .padding(.vertical, 8)
                .padding(.horizontal, 6)
                .overlay(alignment: .topLeading) {
                    if controller.selected?.text.isEmpty ?? true {
                        Text("Write or paste your script here.")
                            .font(.system(size: 13))
                            .foregroundStyle(IslandPalette.tertiary)
                            .padding(.vertical, 8)
                            .padding(.horizontal, 11)
                            .allowsHitTesting(false)
                    }
                }
                .islandCard()
                .id(controller.selectedID)
            HStack(spacing: 10) {
                if let script = controller.selected {
                    Text(summary(of: script))
                        .font(.system(size: 11).monospacedDigit())
                        .foregroundStyle(IslandPalette.secondary)
                }
                Spacer()
                Button("Start", systemImage: "play.fill", action: controller.start)
                    .buttonStyle(IslandButtonStyle(isProminent: true))
                    .disabled(!controller.canStart)
            }
        }
    }

    private func summary(of script: Script) -> String {
        let time = Duration.seconds(script.readingTime(wordsPerMinute: controller.settings.speed))
        return String(localized: "\(script.wordCount) words, \(time.formatted(.time(pattern: .minuteSecond)))")
    }
}

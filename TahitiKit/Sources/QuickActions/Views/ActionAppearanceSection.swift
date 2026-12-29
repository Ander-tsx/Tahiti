import SwiftUI

struct ActionAppearanceSection: View {
    @Binding var draft: ActionDraft
    @State private var isChoosingSymbol = false

    var body: some View {
        Section("Appearance") {
            TextField("Name", text: $draft.name, prompt: Text(verbatim: draft.target?.defaultTitle ?? ""))
            LabeledContent("Symbol") {
                Button { isChoosingSymbol = true } label: {
                    if let symbolName = draft.symbolName {
                        Image(systemName: symbolName).accessibilityLabel(symbolName)
                    } else {
                        Text("Automatic")
                    }
                }
                .popover(isPresented: $isChoosingSymbol) { SymbolPicker(selection: $draft.symbolName) }
            }
            if usesTint {
                LabeledContent("Color") { swatches }
            }
        }
    }

    /// Real app and file icons keep their own colors.
    private var usesTint: Bool {
        draft.symbolName != nil || (draft.kind != .application && draft.kind != .file)
    }

    private var swatches: some View {
        HStack(spacing: 6) {
            ForEach(ActionTint.allCases) { tint in
                let isSelected = draft.tint == tint
                Button { draft.tint = tint } label: {
                    Circle()
                        .fill(tint.color.gradient)
                        .frame(width: 18, height: 18)
                        .overlay {
                            if isSelected { Circle().fill(.white).frame(width: 7, height: 7) }
                        }
                }
                .buttonStyle(.plain)
                .help(tint.title)
                .accessibilityLabel(tint.title)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
    }
}

struct SymbolPicker: View {
    @Binding var selection: String?
    @State private var customName = ""
    @Environment(\.dismiss) private var dismiss

    private static let columns = Array(repeating: GridItem(.fixed(32), spacing: 6), count: 8)
    private static let symbols = [
        "star.fill", "heart.fill", "bolt.fill", "flame.fill", "leaf.fill", "drop.fill", "sun.max.fill", "moon.fill",
        "house.fill", "building.2.fill", "briefcase.fill", "cart.fill", "bag.fill", "gift.fill", "cup.and.saucer.fill",
        "fork.knife", "book.fill", "bookmark.fill", "graduationcap.fill", "pencil", "paintbrush.fill", "hammer.fill",
        "wrench.adjustable.fill", "gearshape.fill", "folder.fill", "doc.fill", "tray.fill", "archivebox.fill",
        "externaldrive.fill", "terminal.fill", "globe", "network", "envelope.fill", "message.fill", "phone.fill",
        "video.fill", "camera.fill", "photo.fill", "music.note", "headphones", "play.fill", "mic.fill",
        "gamecontroller.fill", "tv.fill", "desktopcomputer", "laptopcomputer", "keyboard.fill", "printer.fill",
        "wifi", "lock.fill", "key.fill", "bell.fill", "calendar", "clock.fill", "timer", "chart.bar.fill",
        "map.fill", "location.fill", "airplane", "car.fill", "figure.run", "pawprint.fill", "wand.and.stars",
        "flag.fill",
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            LazyVGrid(columns: Self.columns, spacing: 6) {
                ForEach(Self.symbols, id: \.self) { name in
                    Button { choose(name) } label: {
                        Image(systemName: name)
                            .frame(width: 32, height: 28)
                            .background(
                                selection == name ? Color.accentColor.opacity(0.25) : .clear,
                                in: .rect(cornerRadius: 6)
                            )
                            .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .help(name)
                    .accessibilityLabel(name)
                }
            }
            HStack {
                TextField("Other SF Symbol", text: $customName, prompt: Text("SF Symbol name"))
                    .labelsHidden()
                    .autocorrectionDisabled()
                    .onSubmit { if isCustomNameValid { choose(customName) } }
                Button("Use") { choose(customName) }.disabled(!isCustomNameValid)
                Button("Automatic") { choose(nil) }
            }
        }
        .padding(14)
    }

    private var isCustomNameValid: Bool {
        NSImage(systemSymbolName: customName, accessibilityDescription: nil) != nil
    }

    private func choose(_ name: String?) {
        selection = name
        dismiss()
    }
}

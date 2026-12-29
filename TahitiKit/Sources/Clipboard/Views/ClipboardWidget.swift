import SwiftUI
import TahitiUI

/// The latest copies. One click copies them again.
struct ClipboardWidget: View {
    let store: ClipboardStore
    let artwork: ClipboardArtwork
    let size: WidgetSize

    var body: some View {
        if store.items.isEmpty {
            WidgetMessage(symbolName: "list.clipboard", title: "Nothing Copied Yet")
        } else if size == .small, let item = store.items.first {
            Button { use(item) } label: {
                ClipboardPreview(item: item, artwork: artwork)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    .clipped()
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .help("Copy again")
            .accessibilityLabel(item.accessibilityTitle)
        } else {
            VStack(spacing: 2) {
                ForEach(store.items.prefix(size.rows == 1 ? 2 : 5)) { item in
                    ClipboardRow(item: item, artwork: artwork) { use(item) }
                }
            }
            .padding(8)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
    }

    private func use(_ item: ClipboardItem) {
        Task { await store.use(item) }
    }
}

private struct ClipboardRow: View {
    let item: ClipboardItem
    let artwork: ClipboardArtwork
    let action: () -> Void
    @State private var isHovered = false
    @State private var thumbnail: NSImage?

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                icon.frame(width: 20, height: 20)
                Text(verbatim: title)
                    .font(.system(size: 12))
                    .foregroundStyle(IslandPalette.primary)
                    .lineLimit(1)
                Spacer(minLength: 0)
                if item.isPinned {
                    Image(systemName: "pin.fill")
                        .font(.system(size: 9))
                        .foregroundStyle(IslandPalette.accentTint)
                }
            }
            .padding(.horizontal, 7)
            .frame(height: 32)
            .background(
                isHovered ? IslandPalette.fill : .clear,
                in: .rect(cornerRadius: IslandMetrics.controlRadius, style: .continuous)
            )
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
        .help("Copy again")
        .accessibilityLabel(item.accessibilityTitle)
        .task(id: item.id) {
            if item.kind == .image { thumbnail = await artwork.thumbnail(for: item.id) }
        }
    }

    private var title: String {
        switch item.kind {
        case .image: String(localized: "Image, \(item.dimensions)")
        case .file: item.fileURLs.map(\.lastPathComponent).joined(separator: ", ")
        case .text, .richText, .link, .color:
            item.text.prefix(400).split(whereSeparator: \.isNewline)
                .map { $0.trimmingCharacters(in: .whitespaces) }.first { !$0.isEmpty } ?? ""
        }
    }

    @ViewBuilder private var icon: some View {
        if let thumbnail {
            Color.clear
                .overlay { Image(nsImage: thumbnail).resizable().scaledToFill() }
                .clipShape(.rect(cornerRadius: 5, style: .continuous))
        } else if item.kind == .color, let color = HexColor(item.text)?.color {
            RoundedRectangle(cornerRadius: 5, style: .continuous).fill(color)
        } else if item.kind == .file, let path = item.filePaths.first {
            Image(nsImage: artwork.fileIcon(path: path)).resizable()
        } else {
            Image(systemName: item.symbolName)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(IslandPalette.accentTint)
        }
    }
}

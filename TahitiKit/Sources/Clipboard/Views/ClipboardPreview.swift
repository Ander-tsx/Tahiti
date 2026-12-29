import SwiftUI
import TahitiUI

struct ClipboardPreview: View {
    let item: ClipboardItem
    let artwork: ClipboardArtwork

    var body: some View {
        switch item.kind {
        case .text, .richText: textPreview
        case .link: linkPreview
        case .color: colorPreview
        case .image: ClipboardImagePreview(item: item, artwork: artwork)
        case .file: filePreview
        }
    }

    private var textPreview: some View {
        Text(verbatim: String(item.text.prefix(400)).trimmingCharacters(in: .whitespacesAndNewlines))
            .font(.system(size: 11))
            .foregroundStyle(IslandPalette.primary.opacity(0.9))
            .lineSpacing(1.5)
            .multilineTextAlignment(.leading)
            .padding(10)
    }

    private var linkPreview: some View {
        let url = ClipboardAnalyzer.link(in: item.text)
        return VStack(alignment: .leading, spacing: 5) {
            Image(systemName: "link")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(IslandPalette.accentTint)
                .frame(width: 28, height: 28)
                .background(IslandPalette.accent.opacity(0.16), in: .rect(cornerRadius: 8, style: .continuous))
            Text(verbatim: url?.host()?.replacing(/^www\./, with: "") ?? item.text)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(IslandPalette.primary)
                .lineLimit(1)
            Text(verbatim: url.map(Self.path) ?? "")
                .font(.system(size: 10))
                .foregroundStyle(IslandPalette.secondary)
                .lineLimit(2)
        }
        .padding(10)
    }

    private var colorPreview: some View {
        let hex = HexColor(item.text)
        return Rectangle()
            .fill(hex?.color ?? .clear)
            .overlay {
                Text(verbatim: item.text.trimmingCharacters(in: .whitespacesAndNewlines).uppercased())
                    .font(.system(size: 13, weight: .semibold, design: .monospaced))
                    .foregroundStyle(hex?.prefersDarkText == true ? Color.black : .white)
            }
    }

    private var filePreview: some View {
        VStack(spacing: 6) {
            Image(nsImage: artwork.fileIcon(path: item.filePaths.first ?? "/"))
                .resizable()
                .frame(width: 52, height: 52)
                .overlay(alignment: .bottomTrailing) {
                    if item.filePaths.count > 1 { countBadge }
                }
            Text(verbatim: item.fileURLs.first?.lastPathComponent ?? "")
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(IslandPalette.primary)
                .lineLimit(2)
                .truncationMode(.middle)
                .multilineTextAlignment(.center)
        }
        .padding(8)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var countBadge: some View {
        Text(item.filePaths.count, format: .number)
            .font(.system(size: 10, weight: .bold))
            .foregroundStyle(.white)
            .padding(.horizontal, 5)
            .frame(minWidth: 17, minHeight: 17)
            .background(IslandPalette.accent, in: .capsule)
    }

    private static func path(of url: URL) -> String {
        let path = url.path()
        return path == "/" ? "" : path
    }
}

private struct ClipboardImagePreview: View {
    let item: ClipboardItem
    let artwork: ClipboardArtwork
    @State private var thumbnail: NSImage?

    var body: some View {
        Color.clear
            .overlay {
                if let image = thumbnail ?? artwork.cachedThumbnail(for: item.id) {
                    Image(nsImage: image).resizable().scaledToFill()
                } else {
                    Image(systemName: "photo")
                        .font(.system(size: 24, weight: .light))
                        .foregroundStyle(IslandPalette.tertiary)
                }
            }
            .overlay(alignment: .bottomLeading) {
                Text(verbatim: item.dimensions)
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 5)
                    .padding(.vertical, 2)
                    .background(.black.opacity(0.6), in: .capsule)
                    .padding(6)
            }
            .task(id: item.id) { thumbnail = await artwork.thumbnail(for: item.id) }
    }
}

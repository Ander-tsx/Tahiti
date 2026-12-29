import SwiftUI
import TahitiUI

struct ClipboardCard: View {
    static let size = CGSize(width: 132, height: 142)

    let item: ClipboardItem
    let number: Int?
    let isSelected: Bool
    let artwork: ClipboardArtwork
    let actions: ClipboardCardActions
    @State private var isHovered = false

    var body: some View {
        ZStack(alignment: .topTrailing) {
            ClipboardCardFace(item: item, number: number, artwork: artwork)
                .background(isHovered ? IslandPalette.fillHover : IslandPalette.fill)
                .clipShape(.rect(cornerRadius: IslandMetrics.cardRadius, style: .continuous))
            ClipboardDragSurface(
                loadPayload: actions.loadPayload,
                dragImage: dragImage,
                onClick: { actions.use(false) },
                onDragChange: actions.dragChanged
            )
            controls
        }
        .frame(width: Self.size.width, height: Self.size.height)
        .overlay {
            RoundedRectangle(cornerRadius: IslandMetrics.cardRadius, style: .continuous)
                .strokeBorder(isSelected ? IslandPalette.accent : IslandPalette.hairline, lineWidth: isSelected ? 2 : 1)
                .allowsHitTesting(false)
        }
        .onHover { isHovered = $0 }
        .animation(IslandMotion.press, value: isHovered)
        .contextMenu { ClipboardCardMenu(item: item, actions: actions) }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(item.accessibilityTitle)
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
        .accessibilityAction { actions.use(false) }
        .accessibilityAction(named: item.isPinned ? "Unpin" : "Pin", actions.togglePin)
        .accessibilityAction(named: "Delete", actions.delete)
    }

    private var controls: some View {
        HStack(spacing: 4) {
            if isHovered {
                ClipboardCardButton(title: "Delete", symbolName: "trash.fill", action: actions.delete)
            }
            if isHovered || item.isPinned {
                ClipboardCardButton(
                    title: item.isPinned ? "Unpin" : "Pin",
                    symbolName: item.isPinned ? "pin.fill" : "pin",
                    tint: item.isPinned ? IslandPalette.accent : IslandPalette.primary,
                    action: actions.togglePin
                )
            }
        }
        .padding(6)
    }

    private func dragImage() -> NSImage? {
        let face = ClipboardCardFace(item: item, number: nil, artwork: artwork)
            .frame(width: Self.size.width, height: Self.size.height)
            .background(Color(white: 0.16))
            .clipShape(.rect(cornerRadius: IslandMetrics.cardRadius, style: .continuous))
        let renderer = ImageRenderer(content: face)
        renderer.scale = 2
        return renderer.nsImage
    }
}

private struct ClipboardCardButton: View {
    let title: LocalizedStringKey
    let symbolName: String
    var tint = IslandPalette.primary
    let action: () -> Void

    var body: some View {
        Button(title, systemImage: symbolName, action: action)
            .labelStyle(.iconOnly)
            .buttonStyle(.plain)
            .font(.system(size: 10, weight: .semibold))
            .foregroundStyle(tint)
            .frame(width: 22, height: 22)
            .background(.black.opacity(0.72), in: .circle)
            .contentShape(.circle)
            .help(title)
    }
}

/// The card without interaction, shared with the drag image.
struct ClipboardCardFace: View {
    let item: ClipboardItem
    let number: Int?
    let artwork: ClipboardArtwork

    var body: some View {
        VStack(spacing: 0) {
            ClipboardPreview(item: item, artwork: artwork)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .clipped()
            footer
        }
    }

    private var footer: some View {
        HStack(spacing: 5) {
            sourceIcon.frame(width: 14, height: 14)
            age.lineLimit(1)
            Spacer(minLength: 0)
            if let number {
                Text(verbatim: "⌘\(number)").foregroundStyle(IslandPalette.tertiary)
            }
        }
        .font(.system(size: 10, weight: .medium))
        .foregroundStyle(IslandPalette.secondary)
        .padding(.horizontal, 9)
        .frame(height: 26)
        .background(.black.opacity(0.25))
    }

    private var age: Text {
        if item.copiedAt.timeIntervalSinceNow > -60 { return Text("Now") }
        return Text(item.copiedAt, format: .relative(presentation: .numeric, unitsStyle: .narrow))
    }

    @ViewBuilder private var sourceIcon: some View {
        if let icon = item.sourceBundleID.flatMap(artwork.appIcon) {
            Image(nsImage: icon).resizable()
        } else {
            Image(systemName: item.symbolName)
        }
    }
}

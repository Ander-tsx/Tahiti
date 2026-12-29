import SwiftUI
import TahitiUI

struct ClipboardToolbar: View {
    @Bindable var model: ClipboardTrayModel
    let store: ClipboardStore
    var isSearchFocused: FocusState<Bool>.Binding
    @Namespace private var filterSelection
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: 4) {
            searchField
            Spacer(minLength: 0)
            filters
            if store.isAccessDenied { deniedButton }
            captureButton
            clearMenu
        }
        .frame(height: 28)
    }

    private var searchField: some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass").foregroundStyle(IslandPalette.secondary)
            TextField("Search", text: $model.query, prompt: Text("Search").foregroundStyle(IslandPalette.tertiary))
                .textFieldStyle(.plain)
                .foregroundStyle(IslandPalette.primary)
                .focused(isSearchFocused)
            if !model.query.isEmpty {
                Button("Clear search", systemImage: "xmark.circle.fill") { model.query = "" }
                    .buttonStyle(IslandIconButtonStyle(size: CGSize(width: 22, height: 22)))
                    .padding(.trailing, -6)
            }
        }
        .font(.system(size: 12))
        .padding(.horizontal, 9)
        .frame(width: 176, height: 28)
        .background(IslandPalette.fill, in: .capsule)
        .overlay {
            Capsule().strokeBorder(IslandPalette.accentTint.opacity(isSearchFocused.wrappedValue ? 0.7 : 0))
        }
    }

    private var filters: some View {
        HStack(spacing: 0) {
            ForEach(ClipboardFilter.allCases) { filter in
                FilterButton(filter: filter, isSelected: model.filter == filter, selection: filterSelection) {
                    model.filter = filter
                }
            }
        }
        .background(IslandPalette.fill, in: .capsule)
        .animation(reduceMotion ? nil : IslandMotion.press, value: model.filter)
        .padding(.trailing, 4)
    }

    private var deniedButton: some View {
        Button("Clipboard access is off", systemImage: "hand.raised.fill") {
            NSWorkspace.shared.open(SystemSettingsLink.pasteboard)
        }
        .buttonStyle(IslandIconButtonStyle(tint: IslandPalette.warm))
        .font(.system(size: 12, weight: .medium))
        .help("macOS is blocking clipboard access. Click to open System Settings.")
    }

    private var captureButton: some View {
        let isPaused = store.settings.isPaused
        return Button(
            isPaused ? "Resume saving copies" : "Pause saving copies",
            systemImage: isPaused ? "play.fill" : "pause.fill",
            action: store.toggleCapture
        )
        .buttonStyle(IslandIconButtonStyle(tint: isPaused ? IslandPalette.warm : nil))
        .font(.system(size: 12, weight: .medium))
        .help(isPaused ? "Resume saving copies" : "Pause saving copies")
    }

    private var clearMenu: some View {
        Menu("Clear history", systemImage: "trash") {
            Button("Clear All Except Pinned") { store.clear(includingPinned: false) }
            Button("Clear Everything", role: .destructive) { store.clear(includingPinned: true) }
        }
        .menuStyle(.button)
        .buttonStyle(IslandIconButtonStyle())
        .menuIndicator(.hidden)
        .font(.system(size: 12, weight: .medium))
        .disabled(store.items.isEmpty)
        .help("Clear history")
    }
}

/// Fills its share of the bar edge to edge, so there are no dead gaps between filters.
private struct FilterButton: View {
    let filter: ClipboardFilter
    let isSelected: Bool
    let selection: Namespace.ID
    let action: () -> Void
    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            Image(systemName: filter.symbolName)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(isSelected || isHovered ? IslandPalette.primary : IslandPalette.secondary)
                .frame(width: 36, height: 28)
                .background {
                    if isSelected {
                        Capsule()
                            .fill(IslandPalette.accent)
                            .padding(2)
                            .matchedGeometryEffect(id: "selection", in: selection)
                    }
                }
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
        .help(filter.title)
        .accessibilityLabel(filter.title)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

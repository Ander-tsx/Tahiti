import SwiftUI
import TahitiUI

struct ClipboardToolbar: View {
    @Bindable var model: ClipboardTrayModel
    let store: ClipboardStore
    var isSearchFocused: FocusState<Bool>.Binding

    var body: some View {
        HStack(spacing: 8) {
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
                    .labelStyle(.iconOnly)
                    .buttonStyle(.plain)
                    .foregroundStyle(IslandPalette.secondary)
            }
        }
        .font(.system(size: 12))
        .padding(.horizontal, 9)
        .frame(width: 190, height: 28)
        .background(IslandPalette.fill, in: .capsule)
        .overlay {
            Capsule().strokeBorder(IslandPalette.accent.opacity(isSearchFocused.wrappedValue ? 0.7 : 0))
        }
    }

    private var filters: some View {
        HStack(spacing: 0) {
            ForEach(ClipboardFilter.allCases) { filter in
                let isSelected = model.filter == filter
                Button(filter.title, systemImage: filter.symbolName) { model.filter = filter }
                    .labelStyle(.iconOnly)
                    .buttonStyle(.plain)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(isSelected ? IslandPalette.primary : IslandPalette.secondary)
                    .frame(width: 30, height: 24)
                    .background(isSelected ? IslandPalette.fillHover : .clear, in: .capsule)
                    .contentShape(.capsule)
                    .help(filter.title)
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .padding(2)
        .background(IslandPalette.fill, in: .capsule)
    }

    private var deniedButton: some View {
        Button("Clipboard access is off", systemImage: "hand.raised.fill") {
            NSWorkspace.shared.open(SystemSettingsLink.pasteboard)
        }
        .labelStyle(.iconOnly)
        .buttonStyle(.plain)
        .font(.system(size: 12, weight: .medium))
        .foregroundStyle(IslandPalette.warm)
        .frame(width: 24, height: 28)
        .contentShape(.rect)
        .help("macOS is blocking clipboard access. Click to open System Settings.")
    }

    private var captureButton: some View {
        let isPaused = store.settings.isPaused
        return Button(
            isPaused ? "Resume saving copies" : "Pause saving copies",
            systemImage: isPaused ? "play.fill" : "pause.fill",
            action: store.toggleCapture
        )
        .labelStyle(.iconOnly)
        .buttonStyle(.plain)
        .font(.system(size: 12, weight: .medium))
        .foregroundStyle(isPaused ? IslandPalette.warm : IslandPalette.secondary)
        .frame(width: 24, height: 28)
        .contentShape(.rect)
        .help(isPaused ? "Resume saving copies" : "Pause saving copies")
    }

    private var clearMenu: some View {
        Menu("Clear history", systemImage: "trash") {
            Button("Clear All Except Pinned") { store.clear(includingPinned: false) }
            Button("Clear Everything", role: .destructive) { store.clear(includingPinned: true) }
        }
        .labelStyle(.iconOnly)
        .menuStyle(.button)
        .buttonStyle(.plain)
        .menuIndicator(.hidden)
        .font(.system(size: 12, weight: .medium))
        .foregroundStyle(IslandPalette.secondary)
        .frame(width: 24, height: 28)
        .disabled(store.items.isEmpty)
        .help("Clear history")
    }
}

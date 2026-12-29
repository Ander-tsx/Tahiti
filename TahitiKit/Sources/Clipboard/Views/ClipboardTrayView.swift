import SwiftUI
import TahitiUI

struct ClipboardTrayView: View {
    @State private var model: ClipboardTrayModel
    @State private var isKeyWindow = false
    @FocusState private var isSearchFocused: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// A closing tray can outlast the opening of the next one, so each holds the island and the keyboard on its own.
    @State private var presentation = UUID()
    private let store: ClipboardStore
    private let artwork: ClipboardArtwork

    init(store: ClipboardStore, artwork: ClipboardArtwork, model: ClipboardTrayModel? = nil) {
        self.store = store
        self.artwork = artwork
        _model = State(initialValue: model ?? ClipboardTrayModel(store: store))
    }

    var body: some View {
        let items = model.visibleItems
        VStack(spacing: 10) {
            ClipboardToolbar(model: model, store: store, isSearchFocused: $isSearchFocused)
            if items.isEmpty {
                ClipboardEmptyView(store: store, isFiltering: !store.items.isEmpty)
            } else {
                cards(items)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background {
            KeyboardBridge(wantsFocus: store.wantsKeyboardFocus, onKey: handle, onKeyWindowChange: keyWindowChanged)
        }
        .onChange(of: isSearchFocused) { _, isFocused in setPinned(isFocused, for: "search") }
        .onAppear(perform: store.removeExpired)
        .onDisappear {
            setPinned(false, for: "search")
            if store.keyboardOwner == presentation { store.keyboardOwner = nil }
        }
    }

    private func cards(_ items: [ClipboardItem]) -> some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal) {
                LazyHStack(spacing: 10) {
                    ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                        ClipboardCard(
                            item: item,
                            number: isKeyWindow && index < 9 ? index + 1 : nil,
                            isSelected: item.id == model
                                .selectedID || (isKeyWindow && model.selectedID == nil && index == 0),
                            artwork: artwork,
                            actions: actions(for: item)
                        )
                    }
                }
                .animation(reduceMotion ? nil : IslandMotion.content, value: items.map(\.id))
            }
            .scrollIndicators(.never)
            .onChange(of: model.selectedID) { _, id in
                guard let id else { return }
                withAnimation(reduceMotion ? nil : IslandMotion.content) { proxy.scrollTo(id) }
            }
        }
        .frame(height: ClipboardCard.size.height)
    }

    private func actions(for item: ClipboardItem) -> ClipboardCardActions {
        ClipboardCardActions(
            use: { model.use(item, asPlainText: $0) },
            togglePin: { store.togglePin(item) },
            delete: { store.delete(item) },
            ignoreSource: { store.ignoreSource(of: item) },
            loadPayload: { [storage = store.storage] in await storage.payload(for: item.id) },
            dragChanged: { setPinned($0, for: "drag") }
        )
    }

    private func setPinned(_ isPinned: Bool, for reason: String) {
        store.context.island.setPinned(isPinned, by: "clipboard.\(reason).\(presentation)")
    }

    private func handle(_ event: NSEvent) -> Bool {
        let command = ClipboardKeyCommand(
            event: event, hasQuery: !model.query.isEmpty, hasSelection: model.selectedID != nil
        )
        return command.map(model.handle) ?? false
    }

    private func keyWindowChanged(_ isKey: Bool) {
        isKeyWindow = isKey
        store.keyboardOwner = isKey ? presentation : nil
        if store.wantsKeyboardFocus || !isKey { isSearchFocused = isKey }
        store.wantsKeyboardFocus = false
    }
}

private struct ClipboardEmptyView: View {
    let store: ClipboardStore
    let isFiltering: Bool

    var body: some View {
        if isFiltering {
            IslandEmptyState(
                symbolName: "magnifyingglass", title: "No Matches", message: "Try another search or filter."
            )
        } else if store.isAccessDenied {
            VStack(spacing: 8) {
                IslandEmptyState(
                    symbolName: "hand.raised.fill",
                    title: "Clipboard Access Is Off",
                    message: "Allow Tahiti to paste from other apps in Privacy & Security."
                )
                Button("Open System Settings") { NSWorkspace.shared.open(SystemSettingsLink.pasteboard) }
                    .buttonStyle(IslandButtonStyle(isProminent: true))
            }
            .padding(.bottom, 8)
        } else if store.settings.isPaused {
            IslandEmptyState(
                symbolName: "pause.circle",
                title: "Clipboard Is Paused",
                message: "New copies aren’t saved until you resume."
            )
        } else {
            IslandEmptyState(
                symbolName: "list.clipboard",
                title: "Nothing Copied Yet",
                message: "Text, links, images and files you copy will appear here."
            )
        }
    }
}

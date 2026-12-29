import SwiftUI
import TahitiUI

struct ClipboardTrayView: View {
    @State private var model: ClipboardTrayModel
    @State private var isKeyWindow = false
    @FocusState private var isSearchFocused: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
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
        .onChange(of: isSearchFocused) { _, isFocused in store.context.island.isPinned = isFocused }
        .onAppear(perform: store.removeExpired)
        .onDisappear {
            if isSearchFocused { store.context.island.isPinned = false }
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
            dragChanged: { store.context.island.isPinned = $0 || isSearchFocused }
        )
    }

    private func handle(_ event: NSEvent) -> Bool {
        guard let command = ClipboardKeyCommand(event: event, hasQuery: !model.query.isEmpty) else { return false }
        return model.handle(command)
    }

    private func keyWindowChanged(_ isKey: Bool) {
        isKeyWindow = isKey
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

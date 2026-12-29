import Foundation
import Observation

/// Search, filter and selection for one presentation of the tray.
@MainActor
@Observable
final class ClipboardTrayModel {
    var query = "" { didSet { selectedID = nil } }
    var filter = ClipboardFilter.all { didSet { selectedID = nil } }
    /// Nil until the user navigates; Return then uses the first item, while Delete does nothing.
    var selectedID: UUID?
    @ObservationIgnored let store: ClipboardStore

    init(store: ClipboardStore) {
        self.store = store
    }

    var visibleItems: [ClipboardItem] {
        let query = query.trimmingCharacters(in: .whitespaces)
        return store.items.filter { filter.includes($0) && $0.matches(query) }
    }

    func use(_ item: ClipboardItem, asPlainText: Bool = false) {
        Task { await store.use(item, asPlainText: asPlainText) }
    }

    /// Returns false when the key should reach the search field instead.
    func handle(_ command: ClipboardKeyCommand) -> Bool {
        let items = visibleItems
        let index = items.firstIndex { $0.id == selectedID }
        switch command {
        case .next:
            select(index.map { $0 + 1 } ?? 0, in: items)
        case .previous:
            select(index.map { $0 - 1 } ?? 0, in: items)
        case let .use(asPlainText):
            guard let item = index.map({ items[$0] }) ?? items.first else { return false }
            use(item, asPlainText: asPlainText)
        case let .useNumber(number):
            guard items.indices.contains(number - 1) else { return true }
            use(items[number - 1])
        case .delete:
            guard let index else { return false }
            store.delete(items[index])
            let remaining = visibleItems
            selectedID = remaining.isEmpty ? nil : remaining[min(index, remaining.count - 1)].id
        case .cancel:
            if query.isEmpty { store.context.island.collapse() } else { query = "" }
        }
        return true
    }

    private func select(_ index: Int, in items: [ClipboardItem]) {
        guard !items.isEmpty else { return }
        selectedID = items[min(max(index, 0), items.count - 1)].id
    }
}

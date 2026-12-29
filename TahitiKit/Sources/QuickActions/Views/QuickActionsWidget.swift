import SwiftUI
import TahitiUI

/// The first actions, as many as fit.
struct QuickActionsWidget: View {
    let store: QuickActionsStore
    let size: WidgetSize

    private var columns: Int { size.columns * 2 }

    var body: some View {
        if store.actions.isEmpty {
            WidgetMessage(symbolName: "bolt", title: "No Quick Actions")
        } else {
            let actions = Array(store.actions.prefix(columns * size.rows))
            VStack(spacing: 4) {
                ForEach(0 ..< size.rows, id: \.self) { row in
                    HStack(spacing: 2) {
                        ForEach(0 ..< columns, id: \.self) { column in
                            let index = row * columns + column
                            if actions.indices.contains(index) {
                                ActionButton(store: store, action: actions[index])
                            } else {
                                Color.clear
                            }
                        }
                    }
                }
            }
            .padding(5)
            .task { await store.refreshFiles() }
        }
    }
}

private struct ActionButton: View {
    let store: QuickActionsStore
    let action: QuickAction
    @State private var isHovered = false

    var body: some View {
        let isDimmed = store.missingIDs.contains(action.id) || store.runningIDs.contains(action.id)
        Button { store.open(action) } label: {
            VStack(spacing: 3) {
                ActionIcon(action, size: 40)
                    .opacity(isDimmed ? 0.35 : 1)
                    .overlay {
                        if store.runningIDs.contains(action.id) { ProgressView().controlSize(.small) }
                    }
                Text(verbatim: action.title)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(IslandPalette.primary)
                    .lineLimit(1)
            }
            .padding(.horizontal, 3)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(isHovered ? IslandPalette.fill : .clear, in: .rect(cornerRadius: 10, style: .continuous))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
        .help(Text(verbatim: action.title))
    }
}

import SwiftUI
import TahitiCore
import TahitiUI

struct HomeView: View {
    let home: HomeModule
    @State private var draggedID: String?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let widgets = home.widgets
        VStack(spacing: IslandMetrics.spacing) {
            if widgets.isEmpty {
                emptyState
            } else {
                ScrollView {
                    WidgetGrid(sizes: widgets.map(\.size)) {
                        ForEach(widgets) { WidgetTile(home: home, widget: $0, draggedID: $draggedID) }
                    }
                }
                .scrollIndicators(.never)
                .scrollBounceBehavior(.basedOnSize)
            }
            if home.isEditing {
                WidgetShelf(home: home)
                    .transition(.opacity)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .contentShape(.rect)
        .animation(reduceMotion ? nil : IslandMotion.morph, value: widgets)
        .animation(IslandMotion.content, value: home.isEditing)
        .onDisappear(perform: home.viewDisappeared)
    }

    @ViewBuilder private var emptyState: some View {
        IslandEmptyState(
            symbolName: "square.grid.2x2", title: "Your Home is empty",
            message: "Add the features you want to have at hand."
        )
        if !home.isEditing {
            Button("Add Widgets", action: home.startEditing)
                .buttonStyle(IslandButtonStyle(isProminent: true))
                .padding(.bottom, 18)
        }
    }
}

private struct WidgetTile: View {
    let home: HomeModule
    let widget: HomeWidget
    @Binding var draggedID: String?

    var body: some View {
        if let feature = home.feature(widget.id) {
            let shape = RoundedRectangle(cornerRadius: IslandMetrics.cardRadius, style: .continuous)
            WidgetContent(feature: feature, size: widget.size)
                .frame(width: widget.size.size.width, height: widget.size.size.height)
                .clipShape(shape)
                .islandCard()
                .contentShape(shape)
                .onTapGesture { home.open(widget.id) }
                .allowsHitTesting(!home.isEditing)
                .overlay {
                    if home.isEditing {
                        WidgetEditor(home: home, widget: widget, title: feature.descriptor.title, draggedID: $draggedID)
                    }
                }
                .opacity(draggedID == widget.id ? 0.4 : 1)
                .contextMenu { menu(feature.descriptor) }
                .accessibilityElement(children: .contain)
                .accessibilityLabel(Text(verbatim: feature.descriptor.title))
        }
    }

    @ViewBuilder private func menu(_ descriptor: ModuleDescriptor) -> some View {
        Button("Open \(descriptor.title)") { home.open(widget.id) }
        Divider()
        let sizes = home.sizes(of: widget.id)
        if sizes.count > 1 {
            Picker("Size", selection: Binding(get: { widget.size }, set: { home.resize(widget.id, to: $0) })) {
                ForEach(sizes, id: \.self) { Text($0.title) }
            }
        }
        Button("Remove from Home") { home.remove(widget.id) }
        if !home.isEditing { Button("Edit Widgets", action: home.startEditing) }
    }
}

private struct WidgetContent: View {
    let feature: any IslandModule
    let size: WidgetSize

    var body: some View {
        feature.makeWidget(size)
    }
}

extension WidgetSize {
    var title: LocalizedStringKey {
        switch self {
        case .small: "Small Widget"
        case .medium: "Wide Widget"
        case .tall: "Tall Widget"
        case .large: "Large Widget"
        }
    }
}

import SwiftUI
import TahitiUI

struct IslandRootView: View {
    let model: IslandModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let mode = model.mode
        let layout = model.geometry.layout(for: mode)
        ZStack(alignment: .top) {
            IslandSurface(model: model, mode: mode, layout: layout)
                .id(reduceMotion ? mode.kind : nil)
                .transition(.opacity)
        }
        .padding(.top, layout.topInset)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .animation(reduceMotion ? IslandMotion.content : IslandMotion.morph, value: layout)
        .animation(reduceMotion ? nil : IslandMotion.press, value: model.isHovered)
        .environment(\.colorScheme, .dark)
    }
}

private struct IslandSurface: View {
    let model: IslandModel
    let mode: IslandMode
    let layout: IslandLayout
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let shape = IslandShape(layout: layout, isNotched: model.geometry.isNotched)
        let isExpanded = mode == .expanded
        ZStack(alignment: .top) {
            shape
                .fill(.black)
                .frame(width: layout.size.width, height: layout.size.height)
                .shadow(color: .black.opacity(isExpanded ? 0.4 : 0), radius: 18, y: 8)
            if !model.geometry.isNotched {
                shape
                    .stroke(IslandPalette.hairline, lineWidth: 1)
                    .frame(width: layout.size.width, height: layout.size.height)
            }
            // Content keeps its own size and stays centred while the surface around it moves.
            content
                .frame(width: canvas.width, height: canvas.height, alignment: .top)
                .mask(alignment: .top) {
                    shape.frame(width: layout.size.width, height: layout.size.height)
                }
        }
        .frame(width: canvas.width, height: canvas.height, alignment: .top)
        .scaleEffect(isNudged ? 1.05 : 1, anchor: .top)
        .contextMenu {
            Button("Settings…", action: model.openSettings)
            Button("Quit Tahiti") { NSApp.terminate(nil) }
        }
    }

    /// A small swell acknowledges the pointer before the island opens.
    private var isNudged: Bool { model.isHovered && mode != .expanded && !reduceMotion }

    private var canvas: CGSize { model.geometry.layout(for: .expanded).size }

    private var content: some View {
        ZStack(alignment: .top) {
            switch mode {
            case .idle:
                Color.clear
            case .activity:
                if let featured = model.registry.featured {
                    ActivityView(model: model, activity: featured.activity, layout: layout)
                        .id(featured.module.descriptor.id)
                        .transition(.islandContent)
                }
            case .notice:
                if let notice = model.context.notices.current {
                    NoticeView(notice: notice)
                        .frame(width: layout.size.width - 2 * layout.flare)
                        .padding(.top, layout.size.height - IslandGeometry.noticeHeight)
                        .id(notice.replacementKey ?? notice.id.uuidString)
                        .transition(.islandContent)
                }
            case .expanded:
                ExpandedView(model: model)
                    .transition(.islandContent)
            }
        }
        .modifier(ClosedAccessibility(isClosed: mode != .expanded, open: model.clicked))
    }
}

private struct ClosedAccessibility: ViewModifier {
    let isClosed: Bool
    let open: () -> Void

    func body(content: Content) -> some View {
        if isClosed {
            content
                .accessibilityElement(children: .combine)
                .accessibilityLabel("Tahiti")
                .accessibilityHint("Opens the island")
                .accessibilityAddTraits(.isButton)
                .accessibilityAction(.default, open)
        } else {
            content
        }
    }
}

extension IslandMode {
    enum Kind: Hashable {
        case idle, activity, notice, expanded
    }

    var kind: Kind {
        switch self {
        case .idle: .idle
        case .activity: .activity
        case .notice: .notice
        case .expanded: .expanded
        }
    }
}

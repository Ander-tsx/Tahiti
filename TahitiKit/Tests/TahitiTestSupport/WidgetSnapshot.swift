import SwiftUI
import TahitiUI

/// Renders every widget of a module in one image, as cards on the island.
@MainActor
public func snapshotWidgets(_ module: any IslandModule, name: String) throws {
    let widgets = HStack(alignment: .top, spacing: IslandMetrics.spacing) {
        ForEach(WidgetSize.allCases.filter(module.widgetSizes.contains), id: \.self) { size in
            module.makeWidget(size)
                .frame(width: size.size.width, height: size.size.height)
                .clipShape(.rect(cornerRadius: IslandMetrics.cardRadius, style: .continuous))
                .islandCard()
        }
    }
    try snapshot(widgets, size: CGSize(width: 870, height: 208), name: "widget-\(name)")
}

/// Renders a module at the height it asks for.
@MainActor
public func snapshotFitted(_ module: any IslandModule, name: String) throws {
    let limits = IslandMetrics.contentHeights
    let height = min(max(module.contentHeight, limits.lowerBound), limits.upperBound)
    let size = CGSize(width: IslandMetrics.contentSize.width, height: height)
    try snapshot(module.makeContentView(), size: size, name: "fit-\(name)-\(Int(height))")
}

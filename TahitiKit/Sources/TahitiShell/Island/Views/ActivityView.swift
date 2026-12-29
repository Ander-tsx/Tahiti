import SwiftUI
import TahitiUI

struct ActivityView: View {
    let model: IslandModel
    let activity: LiveActivity
    let layout: IslandLayout

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                slot(activity.leading, edge: .leading)
                Spacer(minLength: 0)
                slot(activity.trailing, edge: .trailing)
            }
            .frame(maxHeight: .infinity)
            if let caption = activity.caption {
                Text(verbatim: caption)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(IslandPalette.primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                    .padding(.horizontal, 6)
                    .frame(maxWidth: .infinity)
                    .frame(height: IslandGeometry.captionSize.height, alignment: .top)
                    .id(caption)
                    .transition(.opacity)
            }
        }
        .padding(.horizontal, IslandGeometry.activityPadding + layout.flare)
        .frame(width: layout.size.width, height: layout.size.height)
        .animation(IslandMotion.content, value: activity.caption)
    }

    private func slot(_ content: AnyView, edge: HorizontalEdge) -> some View {
        content
            .font(.system(size: 12, weight: .medium))
            .foregroundStyle(IslandPalette.primary)
            .lineLimit(1)
            .frame(maxWidth: IslandMetrics.activitySlotSize.width, maxHeight: IslandMetrics.activitySlotSize.height)
            .fixedSize(horizontal: true, vertical: false)
            .onGeometryChange(for: CGFloat.self, of: \.size.width) { model.setSlotWidth($0, at: edge) }
    }
}

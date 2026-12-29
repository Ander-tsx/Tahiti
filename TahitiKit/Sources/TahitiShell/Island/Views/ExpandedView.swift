import SwiftUI
import TahitiUI

struct ExpandedView: View {
    let model: IslandModel

    var body: some View {
        VStack(spacing: 0) {
            IslandHeader(model: model)
                .frame(width: IslandMetrics.contentSize.width, height: model.geometry.contentTop - headerGap)
                .padding(.bottom, headerGap)
            content
                .frame(width: IslandMetrics.contentSize.width, height: model.contentHeight, alignment: .top)
                .overlay(alignment: .bottom) { toast }
        }
        // Laid out at its own size from the start, so nothing reflows while the surface opens.
        .fixedSize()
    }

    private var headerGap: CGFloat { model.geometry.hasCameraHousing ? 10 : 8 }

    private var content: some View {
        ZStack(alignment: .top) {
            if model.showsAllFeatures {
                FeatureLauncher(features: model.launcherFeatures, open: model.select)
                    .transition(.islandContent)
            } else if let module = model.selectedModule {
                ModuleContentView(module: module)
                    .id(module.descriptor.id)
                    .transition(.islandContent)
            } else {
                VStack(spacing: IslandMetrics.spacing) {
                    IslandEmptyState(
                        symbolName: "square.grid.2x2",
                        title: "Nothing here yet",
                        message: "Turn on the features you want in Settings."
                    )
                    Button("Open Settings", action: model.openSettings)
                        .buttonStyle(IslandButtonStyle())
                }
                .padding(.vertical, 24)
            }
        }
        .animation(IslandMotion.content, value: model.selectedModule?.descriptor.id)
        .animation(IslandMotion.content, value: model.showsAllFeatures)
    }

    private var toast: some View {
        ZStack {
            if let notice = model.context.notices.current {
                NoticeToast(notice: notice)
                    .id(notice.replacementKey ?? notice.id.uuidString)
                    .transition(.islandContent)
            }
        }
        .padding(.bottom, 6)
        .animation(IslandMotion.content, value: model.context.notices.current)
        .allowsHitTesting(false)
    }
}

private struct ModuleContentView: View {
    let module: any IslandModule

    var body: some View {
        module.makeContentView()
    }
}

import SwiftUI
import TahitiUI

struct SystemWidget: View {
    let module: SystemMonitorModule
    let size: WidgetSize

    var body: some View {
        VStack(spacing: 0) {
            switch size {
            case .small:
                SystemTile(module: module, kind: .processor)
                SystemTile(module: module, kind: .memory)
            case .medium:
                pair(.processor, .memory)
            case .tall:
                ForEach([SystemTile.Kind.processor, .memory, .storage], id: \.self) {
                    SystemTile(module: module, kind: $0)
                }
            case .large:
                pair(.processor, .memory)
                pair(.network, .storage)
                if module.reading?.battery == nil {
                    SystemTile(module: module, kind: .heat)
                } else {
                    pair(.battery, .heat)
                }
            }
        }
        .padding(size == .small ? 4 : 3)
        .environment(\.meterDensity, size.columns == 1 ? .iconsOnly : .tight)
        .onVisibilityChange { module.setVisible($1, id: $0, includingApps: false) }
    }

    private func pair(_ first: SystemTile.Kind, _ second: SystemTile.Kind) -> some View {
        HStack(spacing: 0) {
            SystemTile(module: module, kind: first)
            SystemTile(module: module, kind: second)
        }
    }
}

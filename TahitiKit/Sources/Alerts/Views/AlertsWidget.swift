import SwiftUI
import TahitiUI

struct AlertsWidget: View {
    let module: AlertsModule
    let size: WidgetSize

    var body: some View {
        let kinds = kinds
        VStack(spacing: 0) {
            ForEach(Array(stride(from: 0, to: kinds.count, by: size.columns)), id: \.self) { start in
                HStack(spacing: 0) {
                    ForEach(kinds[start ..< min(start + size.columns, kinds.count)], id: \.self) {
                        StatusTile(module: module, kind: $0)
                    }
                }
            }
        }
    }

    private var kinds: [StatusTile.Kind] {
        let all = StatusTile.Kind.available(hasBattery: module.status.power?.battery != nil)
        return Array(all.prefix(size.columns * size.rows))
    }
}

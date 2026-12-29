import SwiftUI
import TahitiUI

struct TeleprompterWidget: View {
    let controller: TeleprompterController
    let size: WidgetSize

    var body: some View {
        if let script = controller.selected, let title = script.title {
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: title)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(IslandPalette.primary)
                    .lineLimit(size == .small ? 2 : 1)
                Spacer(minLength: 0)
                HStack {
                    if size != .small {
                        Text(controller.summary(of: script))
                            .font(.system(size: 11).monospacedDigit())
                            .foregroundStyle(IslandPalette.secondary)
                        Spacer(minLength: 0)
                    }
                    Button("Start", systemImage: "play.fill", action: controller.present)
                        .buttonStyle(IslandButtonStyle(isProminent: true))
                }
            }
            .widgetPadding()
        } else {
            WidgetMessage(symbolName: "text.viewfinder", title: "No scripts yet")
        }
    }
}

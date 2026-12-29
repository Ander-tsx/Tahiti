import SwiftUI
import TahitiUI

struct ConverterWidget: View {
    let controller: ConverterController
    @State private var isTargeted = false

    var body: some View {
        content
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(isTargeted ? IslandPalette.accent.opacity(0.45) : .clear)
            .overlay {
                RoundedRectangle(cornerRadius: IslandMetrics.cardRadius - 5, style: .continuous)
                    .strokeBorder(
                        isTargeted ? IslandPalette.accentTint : IslandPalette.tertiary,
                        style: StrokeStyle(lineWidth: 1, dash: [5, 4])
                    )
                    .padding(6)
            }
            .contentShape(.rect)
            .dropDestination(for: URL.self) { urls, _ in
                let files = urls.filter(\.isFileURL)
                guard !files.isEmpty else { return false }
                controller.receive(files)
                controller.show()
                return true
            } isTargeted: {
                isTargeted = $0
            }
            .animation(IslandMotion.content, value: isTargeted)
    }

    @ViewBuilder private var content: some View {
        switch controller.phase {
        case let .converting(progress):
            VStack(spacing: 6) {
                ProgressView(value: progress).tint(IslandPalette.accentTint).frame(maxWidth: 160)
                Text("Converting…")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(IslandPalette.secondary)
            }
            .padding(.horizontal, 18)
        case .finished:
            WidgetMessage(symbolName: "checkmark.circle.fill", title: "Ready")
        case .choosing:
            WidgetMessage(
                symbolName: "square.and.arrow.down",
                title: isTargeted ? "Drop to convert" : "Drop files here"
            )
        }
    }
}

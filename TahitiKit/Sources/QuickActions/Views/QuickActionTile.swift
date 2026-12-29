import SwiftUI
import TahitiUI

struct QuickActionTile: View {
    static let height: CGFloat = 86

    let action: QuickAction
    let isRunning: Bool
    let isMissing: Bool
    let run: () -> Void
    @State private var isHovered = false

    var body: some View {
        VStack(spacing: 4) {
            ActionIcon(action, size: 44)
                .opacity(isMissing || isRunning ? 0.35 : 1)
                .overlay { status }
            Text(verbatim: action.title)
                .font(.system(size: 10.5, weight: .medium))
                .foregroundStyle(isMissing ? IslandPalette.secondary : IslandPalette.primary)
                .lineLimit(1)
                .minimumScaleFactor(0.85)
        }
        .padding(.horizontal, 3)
        .frame(maxWidth: .infinity)
        .frame(height: Self.height)
        .background(
            isHovered ? IslandPalette.fillHover : IslandPalette.fill,
            in: .rect(cornerRadius: IslandMetrics.cardRadius, style: .continuous)
        )
        .contentShape(.rect(cornerRadius: IslandMetrics.cardRadius, style: .continuous))
        .onHover { isHovered = $0 }
        .animation(IslandMotion.press, value: isHovered)
        // A button would claim the mouse and prevent dragging the tile.
        .onTapGesture(perform: run)
        .help(help)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(action.title)
        .accessibilityValue(accessibilityStatus)
        .accessibilityAddTraits(.isButton)
        .accessibilityAction(.default, run)
    }

    @ViewBuilder private var status: some View {
        if isRunning {
            ProgressView().controlSize(.small).environment(\.colorScheme, .dark)
        } else if isMissing {
            Image(systemName: "questionmark")
                .font(.system(size: 18, weight: .bold))
                .foregroundStyle(IslandPalette.warm)
        }
    }

    private var help: String {
        if isMissing {
            return String(localized: "\(action.title) can’t be found. Click to choose it again in Settings.")
        }
        guard let shortcut = action.shortcut else { return action.title }
        return "\(action.title) (\(shortcut.displayString))"
    }

    private var accessibilityStatus: Text {
        if isRunning { return Text("Running") }
        return isMissing ? Text("Missing") : Text(verbatim: "")
    }
}

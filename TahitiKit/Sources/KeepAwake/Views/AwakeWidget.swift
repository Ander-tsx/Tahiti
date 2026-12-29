import SwiftUI
import TahitiUI

struct AwakeWidget: View {
    private static let presets: [AwakeSession.Plan] = [.indefinite, .duration(1800), .duration(3600), .duration(7200)]

    let controller: AwakeController
    let size: WidgetSize

    var body: some View {
        AwakeReadout(session: controller.session) { progress, title, subtitle in
            switch size {
            case .medium: medium(progress: progress, title: title, subtitle: subtitle)
            case .tall, .large: toggle { tall(progress: progress, title: title, subtitle: subtitle) }
            case .small: toggle { small(progress: progress, title: title) }
            }
        }
    }

    private func small(progress: Double, title: Text) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                dial(progress, side: 38)
                title
                    .font(.system(size: 15, weight: .semibold, design: .rounded))
                    .foregroundStyle(IslandPalette.primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            Spacer(minLength: 0)
            Text("Keep Awake")
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(IslandPalette.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .widgetPadding()
    }

    private func medium(progress: Double, title: Text, subtitle: Text) -> some View {
        HStack(spacing: 12) {
            Button(action: controller.toggle) { dial(progress, side: 60) }
                .buttonStyle(.plain)
                .accessibilityLabel("Keep Awake")
                .accessibilityAddTraits(controller.session == nil ? [] : .isSelected)
            VStack(alignment: .leading, spacing: 0) {
                texts(title: title, subtitle: subtitle, alignment: .leading)
                Spacer(minLength: 0)
                HStack(spacing: 5) {
                    ForEach(Array(Self.presets.enumerated()), id: \.offset) { preset($0.element) }
                }
            }
        }
        .widgetPadding()
    }

    private func tall(progress: Double, title: Text, subtitle: Text) -> some View {
        VStack(spacing: 12) {
            dial(progress, side: 84)
            texts(title: title, subtitle: subtitle, alignment: .center)
        }
        .widgetPadding(alignment: .center)
    }

    private func texts(title: Text, subtitle: Text, alignment: HorizontalAlignment) -> some View {
        VStack(alignment: alignment, spacing: 1) {
            title
                .font(.system(size: 15, weight: .semibold, design: .rounded))
                .foregroundStyle(IslandPalette.primary)
            subtitle
                .font(.system(size: 11))
                .foregroundStyle(IslandPalette.secondary)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.8)
    }

    private func dial(_ progress: Double, side: CGFloat) -> some View {
        AwakeDial(isOn: controller.session != nil, progress: progress, side: side)
    }

    private func toggle(@ViewBuilder label: () -> some View) -> some View {
        Button(action: controller.toggle) { label().contentShape(.rect) }
            .buttonStyle(.plain)
            .accessibilityAddTraits(controller.session == nil ? [] : .isSelected)
            .help(controller.session == nil ? "Keep this Mac awake" : "Turn off")
    }

    private func preset(_ plan: AwakeSession.Plan) -> some View {
        let isCurrent = controller.session?.plan == plan
        return Button { controller.start(plan) } label: {
            Group {
                if case let .duration(duration) = plan {
                    Text(AwakeFormat.duration(duration))
                } else {
                    Image(systemName: "infinity").accessibilityLabel("Until you turn it off")
                }
            }
            .font(.system(size: 11, weight: .medium))
            .foregroundStyle(IslandPalette.primary)
            .lineLimit(1)
            .frame(maxWidth: .infinity, minHeight: 22)
            .background(isCurrent ? IslandPalette.accent : IslandPalette.fill, in: .capsule)
            .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isCurrent ? .isSelected : [])
    }
}

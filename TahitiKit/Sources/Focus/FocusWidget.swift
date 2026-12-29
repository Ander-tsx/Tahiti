import SwiftUI
import TahitiUI

struct FocusWidget: View {
    let controller: FocusController
    let size: WidgetSize

    private var timer: FocusTimer { controller.timer }

    var body: some View {
        FocusTimeline(timer: timer) { date in
            switch size {
            case .small: small(at: date)
            case .medium: medium(at: date)
            case .tall, .large: tall(at: date)
            }
        }
        .animation(IslandMotion.content, value: timer.activity)
    }

    private func small(at date: Date) -> some View {
        Button(action: controller.toggle) {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 8) {
                    ring(at: date, lineWidth: 4) {
                        Image(systemName: timer.endDate == nil ? "play.fill" : "pause.fill")
                            .font(.system(size: 12))
                            .foregroundStyle(timer.phase.tint)
                    }
                    .frame(width: 38, height: 38)
                    time(at: date, size: 15)
                }
                Spacer(minLength: 0)
                Text(verbatim: timer.phase.title)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(IslandPalette.secondary)
                    .lineLimit(1)
            }
            .widgetPadding()
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .help(timer.activity.actionTitle)
        .accessibilityHint(timer.activity.actionTitle)
    }

    private func medium(at date: Date) -> some View {
        HStack(spacing: 12) {
            ring(at: date, lineWidth: 5) { time(at: date, size: 14) }
                .frame(width: 62, height: 62)
            VStack(alignment: .leading, spacing: 0) {
                Text(verbatim: timer.phase.title)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(IslandPalette.primary)
                Spacer(minLength: 0)
                HStack(spacing: 6) {
                    primaryButton
                    Button("Skip", systemImage: "forward.end.fill", action: controller.skip)
                        .labelStyle(.iconOnly)
                        .buttonStyle(IslandButtonStyle())
                        .help("Skip to the next phase")
                }
            }
        }
        .widgetPadding()
    }

    private func tall(at date: Date) -> some View {
        VStack(spacing: 0) {
            ring(at: date, lineWidth: 7) {
                VStack(spacing: 0) {
                    time(at: date, size: 22)
                    Text(verbatim: timer.phase.title)
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(IslandPalette.secondary)
                }
            }
            .frame(width: 116, height: 116)
            Spacer(minLength: 0)
            primaryButton
        }
        .widgetPadding(alignment: .center)
    }

    private var primaryButton: some View {
        Button(action: controller.toggle) {
            Label(timer.activity.actionTitle, systemImage: timer.endDate == nil ? "play.fill" : "pause.fill")
                .lineLimit(1)
        }
        .buttonStyle(IslandButtonStyle(isProminent: true))
    }

    private func ring(at date: Date, lineWidth: CGFloat, @ViewBuilder center: () -> some View) -> some View {
        ZStack {
            FocusRing(
                fraction: timer.remaining(at: date) / timer.duration,
                tint: timer.phase.tint,
                lineWidth: lineWidth
            )
            center()
        }
    }

    private func time(at date: Date, size: CGFloat) -> some View {
        Text(verbatim: FocusFormat.countdown(timer.remaining(at: date)))
            .font(.system(size: size, weight: .semibold, design: .rounded).monospacedDigit())
            .foregroundStyle(IslandPalette.primary)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
    }
}

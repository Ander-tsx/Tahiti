import SwiftUI
import TahitiUI

/// The main switch. The ring empties as a timed session runs out.
struct AwakeStatusCard: View {
    let session: AwakeSession?
    let toggle: () -> Void
    @State private var isHovered = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Button(action: toggle) {
            content
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .contentShape(.rect(cornerRadius: IslandMetrics.cardRadius))
        }
        .buttonStyle(.plain)
        .background(
            isHovered ? IslandPalette.fillHover : IslandPalette.fill,
            in: .rect(cornerRadius: IslandMetrics.cardRadius, style: .continuous)
        )
        .onHover { isHovered = $0 }
        .animation(IslandMotion.press, value: isHovered)
        .animation(reduceMotion ? nil : IslandMotion.content, value: session)
        .accessibilityAddTraits(session == nil ? [] : .isSelected)
        .accessibilityHint(session == nil ? "Starts keeping your Mac awake" : "Lets your Mac sleep")
        .help(session == nil ? "Keep this Mac awake" : "Turn off")
    }

    @ViewBuilder private var content: some View {
        if let session, let end = session.endDate {
            TimelineView(CountdownSchedule(end: end)) { timeline in
                layout(
                    progress: session.remainingFraction(at: timeline.date),
                    title: Text(AwakeFormat.remaining(until: end, from: timeline.date)).monospacedDigit(),
                    subtitle: Text("Awake until \(AwakeFormat.time(end))")
                )
            }
        } else if let session {
            layout(progress: 1, title: Text("Awake"), subtitle: Text(session.plan.summary))
        } else {
            layout(progress: 0, title: Text("Off"), subtitle: Text("Click to keep awake"))
        }
    }

    private func layout(progress: Double, title: Text, subtitle: Text) -> some View {
        VStack(spacing: 10) {
            dial(progress: progress)
            VStack(spacing: 2) {
                title
                    .font(.system(size: 17, weight: .semibold, design: .rounded))
                    .foregroundStyle(IslandPalette.primary)
                subtitle
                    .font(.system(size: 11))
                    .foregroundStyle(IslandPalette.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
        }
        .padding(.horizontal, 10)
    }

    private func dial(progress: Double) -> some View {
        ZStack {
            Circle()
                .fill(session == nil ? IslandPalette.fill : IslandPalette.accent.opacity(0.18))
            Circle()
                .inset(by: 2)
                .stroke(IslandPalette.hairline, lineWidth: 4)
            Circle()
                .inset(by: 2)
                .trim(from: 0, to: progress)
                .stroke(IslandPalette.accent, style: StrokeStyle(lineWidth: 4, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Image(systemName: session == nil ? "cup.and.saucer" : "cup.and.saucer.fill")
                .font(.system(size: 28, weight: .medium))
                .foregroundStyle(session == nil ? IslandPalette.secondary : IslandPalette.accentTint)
        }
        .frame(width: 84, height: 84)
        .accessibilityHidden(true)
    }
}

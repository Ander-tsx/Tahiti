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

    private var content: some View {
        AwakeReadout(session: session) { progress, title, subtitle in
            VStack(spacing: 10) {
                AwakeDial(isOn: session != nil, progress: progress, side: 84)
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
    }
}

/// Describes a session in two texts and the part of it that is left, and keeps them up to date.
struct AwakeReadout<Content: View>: View {
    let session: AwakeSession?
    @ViewBuilder let content: (_ progress: Double, _ title: Text, _ subtitle: Text) -> Content

    var body: some View {
        if let session, let end = session.endDate {
            TimelineView(CountdownSchedule(end: end)) { timeline in
                content(
                    session.remainingFraction(at: timeline.date),
                    Text(AwakeFormat.remaining(until: end, from: timeline.date)).monospacedDigit(),
                    Text("Awake until \(AwakeFormat.time(end))")
                )
            }
        } else if let session {
            content(1, Text("Awake"), Text(session.plan.summary))
        } else {
            content(0, Text("Off"), Text("Click to keep awake"))
        }
    }
}

struct AwakeDial: View {
    let isOn: Bool
    let progress: Double
    let side: CGFloat

    var body: some View {
        let lineWidth = max(side / 21, 2.5)
        ZStack {
            Circle()
                .fill(isOn ? IslandPalette.accent.opacity(0.18) : IslandPalette.fill)
            Circle()
                .inset(by: lineWidth / 2)
                .stroke(IslandPalette.hairline, lineWidth: lineWidth)
            Circle()
                .inset(by: lineWidth / 2)
                .trim(from: 0, to: progress)
                .stroke(IslandPalette.accent, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Image(systemName: isOn ? "cup.and.saucer.fill" : "cup.and.saucer")
                .font(.system(size: side / 3, weight: .medium))
                .foregroundStyle(isOn ? IslandPalette.accentTint : IslandPalette.secondary)
        }
        .frame(width: side, height: side)
        .accessibilityHidden(true)
    }
}

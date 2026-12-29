import SwiftUI
import TahitiUI

struct FocusView: View {
    let controller: FocusController
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var timer: FocusTimer { controller.timer }

    var body: some View {
        HStack(spacing: 32) {
            FocusTimeline(timer: timer) { date in ring(at: date) }
                .frame(width: 160, height: 160)
            VStack(alignment: .leading, spacing: 0) {
                header
                Spacer(minLength: 0)
                FocusTimeline(timer: timer) { date in statistics(at: date) }
                Spacer(minLength: 0)
                controls
            }
            .padding(.vertical, 16)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .animation(reduceMotion ? nil : IslandMotion.content, value: timer.phase)
        .animation(reduceMotion ? nil : IslandMotion.content, value: timer.activity)
    }

    private func ring(at date: Date) -> some View {
        let remaining = timer.remaining(at: date)
        return ZStack {
            FocusRing(fraction: remaining / timer.duration, tint: timer.phase.tint, lineWidth: 9)
            VStack(spacing: 2) {
                Text(verbatim: FocusFormat.countdown(remaining))
                    .font(.system(size: remaining >= 3600 ? 26 : 34, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(IslandPalette.primary)
                Text(status)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(IslandPalette.secondary)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var status: LocalizedStringKey {
        switch timer.activity {
        case .idle: "Ready"
        case .running: "Remaining"
        case .paused: "Paused"
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label {
                Text(timer.phase.title)
            } icon: {
                Image(systemName: timer.phase.symbolName).foregroundStyle(timer.phase.tint)
            }
            .font(.system(size: 17, weight: .semibold))
            .foregroundStyle(IslandPalette.primary)
            sessionDots
        }
    }

    private var sessionDots: some View {
        let total = max(controller.settings.sessionsBeforeLongBreak, timer.completedSessions)
        return HStack(spacing: 6) {
            ForEach(0 ..< total, id: \.self) { index in
                let isCurrent = index == timer.completedSessions && timer.phase == .focus && !timer.isIdle
                Capsule()
                    .fill(index < timer.completedSessions ? IslandPalette.accent : IslandPalette.fillHover)
                    .overlay {
                        if isCurrent { Capsule().strokeBorder(IslandPalette.accentTint, lineWidth: 1.5) }
                    }
                    .frame(width: isCurrent ? 16 : 7, height: 7)
            }
        }
        .accessibilityElement()
        .accessibilityLabel("\(timer.completedSessions) of \(total) sessions completed")
    }

    @ViewBuilder
    private func statistics(at date: Date) -> some View {
        if let phase = controller.phaseFinishedAway {
            Label(
                phase == .focus ? "Focus finished while you were away" : "Break finished while you were away",
                systemImage: "moon.zzz.fill"
            )
            .font(.system(size: 12, weight: .medium))
            .foregroundStyle(IslandPalette.warm)
        } else {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(verbatim: FocusFormat.total(controller.focusedToday(at: date)))
                    .font(.system(size: 15, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(IslandPalette.primary)
                Text("focused today")
                    .font(.system(size: 12))
                    .foregroundStyle(IslandPalette.secondary)
            }
        }
    }

    private var controls: some View {
        HStack(spacing: 8) {
            Button(action: controller.toggle) {
                Label(primaryTitle, systemImage: timer.endDate == nil ? "play.fill" : "pause.fill")
                    .frame(minWidth: 78)
            }
            .buttonStyle(IslandButtonStyle(isProminent: true))
            Button("5 min", systemImage: "plus", action: controller.addFiveMinutes)
                .buttonStyle(IslandButtonStyle())
                .help("Add 5 minutes")
                .accessibilityLabel("Add 5 minutes")
            Button("Skip", systemImage: "forward.end.fill", action: controller.skip)
                .labelStyle(.iconOnly)
                .buttonStyle(IslandButtonStyle())
                .help("Skip to the next phase")
            Button("Reset", systemImage: "arrow.counterclockwise", action: controller.reset)
                .labelStyle(.iconOnly)
                .buttonStyle(IslandButtonStyle())
                .help(timer.isIdle ? "Start the cycle over" : "Reset this phase")
                .disabled(!controller.canReset)
        }
        .fixedSize()
    }

    private var primaryTitle: LocalizedStringKey {
        switch timer.activity {
        case .idle: "Start"
        case .running: "Pause"
        case .paused: "Resume"
        }
    }
}

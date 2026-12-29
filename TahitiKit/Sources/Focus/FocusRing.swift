import SwiftUI
import TahitiUI

struct FocusRing: View {
    let fraction: Double
    let tint: Color
    let lineWidth: CGFloat

    var body: some View {
        ZStack {
            Circle().stroke(tint.opacity(0.18), lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: min(max(fraction, 0), 1))
                .stroke(tint, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
        }
        .padding(lineWidth / 2)
        .accessibilityHidden(true)
    }
}

/// Redraws once per second, on the exact second, and only while the timer runs.
struct FocusTimeline<Content: View>: View {
    let timer: FocusTimer
    @ViewBuilder let content: (Date) -> Content

    var body: some View {
        if let endDate = timer.endDate {
            TimelineView(.periodic(from: endDate.addingTimeInterval(-timer.duration.rounded(.up)), by: 1)) { timeline in
                content(timeline.date)
            }
        } else {
            content(.now)
        }
    }
}

struct FocusActivityRing: View {
    let controller: FocusController

    var body: some View {
        FocusTimeline(timer: controller.timer) { date in
            FocusRing(
                fraction: controller.timer.remaining(at: date) / controller.timer.duration,
                tint: controller.timer.phase.tint,
                lineWidth: 2.5
            )
            .frame(width: 16, height: 16)
        }
    }
}

struct FocusActivityTime: View {
    let controller: FocusController

    var body: some View {
        FocusTimeline(timer: controller.timer) { date in
            Text(verbatim: FocusFormat.countdown(controller.timer.remaining(at: date)))
                .font(.system(size: 12, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(controller.timer.phase.tint)
                .lineLimit(1)
                .fixedSize()
        }
    }
}

import SwiftUI
import TahitiUI

struct ReadingView: View {
    let controller: TeleprompterController
    let script: Script
    @State private var isHovered = false

    var body: some View {
        let settings = controller.settings
        PrompterText(
            text: script.text, fontSize: settings.fontSize,
            duration: script.readingTime(wordsPerMinute: settings.speed),
            isRunning: controller.isRunning, restartCount: controller.restartCount, onMove: controller.moved
        )
        .padding(.horizontal, 14)
        .scaleEffect(x: settings.isMirrored ? -1 : 1)
        .mask(fade)
        .contentShape(.rect)
        .onTapGesture(perform: controller.toggle)
        .overlay(alignment: .leading) { marker }
        .overlay { countdown }
        .overlay(alignment: .bottom) {
            if showsControls {
                ReadingControls(controller: controller)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .onHover { isHovered = $0 }
        .animation(IslandMotion.content, value: showsControls)
        .accessibilityLabel(Text(verbatim: script.text))
    }

    private var showsControls: Bool { isHovered || controller.phase == .paused }

    /// Points at the line to read.
    private var marker: some View {
        Image(systemName: "arrowtriangle.right.fill")
            .font(.system(size: 9))
            .foregroundStyle(IslandPalette.accentTint)
            .offset(y: IslandMetrics.contentSize.height * -0.14 + controller.settings.fontSize * 0.6)
            .accessibilityHidden(true)
    }

    @ViewBuilder private var countdown: some View {
        if case let .countdown(number) = controller.phase {
            Text(number, format: .number)
                .font(.system(size: 72, weight: .bold, design: .rounded))
                .contentTransition(.numericText(countsDown: true))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(.black.opacity(0.72))
                .animation(IslandMotion.content, value: number)
                .allowsHitTesting(false)
        }
    }

    private var fade: some View {
        LinearGradient(
            stops: [
                .init(color: .clear, location: 0), .init(color: .black, location: 0.16),
                .init(color: .black, location: 0.7), .init(color: .clear, location: 1),
            ],
            startPoint: .top, endPoint: .bottom
        )
    }
}

private struct ReadingControls: View {
    let controller: TeleprompterController

    var body: some View {
        HStack(spacing: 4) {
            Button("Back to Script", systemImage: "chevron.left", action: controller.stop)
                .help("Back to Script")
            Button("Start Over", systemImage: "arrow.counterclockwise", action: controller.restart)
                .help("Start Over")
            Button(
                controller.isRunning ? "Pause" : "Play",
                systemImage: controller.isRunning ? "pause.fill" : "play.fill", action: controller.toggle
            )
            Spacer(minLength: 6)
            Text(Duration.seconds(controller.timeLeft).formatted(.time(pattern: .minuteSecond)))
                .font(.system(size: 11, weight: .medium).monospacedDigit())
                .foregroundStyle(IslandPalette.secondary)
                .accessibilityLabel("Time left")
            Spacer(minLength: 6)
            stepper("Speed", value: "\(controller.settings.speed)", symbols: ("minus", "plus")) {
                controller.changeSpeed(by: $0)
            }
            .help("Words per minute")
            stepper("Text Size", value: nil, symbols: ("textformat.size.smaller", "textformat.size.larger")) {
                controller.changeFontSize(by: Double($0))
            }
            .help("Text Size")
        }
        .buttonStyle(IslandIconButtonStyle())
        .padding(.horizontal, 6)
        .frame(height: 36)
        .background(Color(white: 0.13), in: .capsule)
        .padding(.horizontal, 40)
        .padding(.bottom, 4)
    }

    private func stepper(
        _ title: LocalizedStringKey, value: String?, symbols: (String, String), change: @escaping (Int) -> Void
    ) -> some View {
        HStack(spacing: 0) {
            Button("Decrease", systemImage: symbols.0) { change(-1) }
            if let value {
                Text(verbatim: value)
                    .font(.system(size: 11, weight: .medium).monospacedDigit())
                    .frame(width: 26)
            }
            Button("Increase", systemImage: symbols.1) { change(1) }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(title)
    }
}

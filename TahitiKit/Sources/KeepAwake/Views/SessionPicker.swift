import SwiftUI
import TahitiUI

struct SessionPicker: View {
    enum Mode: CaseIterable {
        case duration, clockTime, apps

        var title: LocalizedStringKey {
            switch self {
            case .duration: "For"
            case .clockTime: "Until"
            case .apps: "While apps run"
            }
        }
    }

    let session: AwakeSession?
    let apps: [RunningApp]
    let start: (AwakeSession.Plan) -> Void
    @State private var mode: Mode

    init(
        session: AwakeSession?,
        apps: [RunningApp],
        initialMode: Mode? = nil,
        start: @escaping (AwakeSession.Plan) -> Void
    ) {
        self.session = session
        self.apps = apps
        self.start = start
        _mode = State(initialValue: initialMode ?? Mode(plan: session?.plan))
    }

    var body: some View {
        VStack(spacing: 10) {
            modeSwitch
            Group {
                switch mode {
                case .duration: DurationPicker(current: session?.plan, start: start)
                case .clockTime: ClockTimePicker(start: start)
                case .apps: AppPicker(apps: apps, current: session?.plan, start: start)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .padding(8)
        .islandCard()
    }

    private var modeSwitch: some View {
        HStack(spacing: 2) {
            ForEach(Mode.allCases, id: \.self) { item in
                Button { mode = item } label: {
                    Text(item.title)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(item == mode ? IslandPalette.primary : IslandPalette.secondary)
                        .frame(maxWidth: .infinity, minHeight: 22)
                        .background(item == mode ? IslandPalette.fillHover : .clear, in: .capsule)
                        .contentShape(.capsule)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(item == mode ? .isSelected : [])
            }
        }
        .padding(2)
        .background(IslandPalette.hairline, in: .capsule)
    }
}

private extension SessionPicker.Mode {
    init(plan: AwakeSession.Plan?) {
        self = switch plan {
        case .until: .clockTime
        case .whileRunning: .apps
        case .duration, .indefinite, nil: .duration
        }
    }
}

private struct DurationPicker: View {
    let current: AwakeSession.Plan?
    let start: (AwakeSession.Plan) -> Void
    @State private var custom: TimeInterval = 90 * 60

    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 6) {
                preset(.indefinite) { Image(systemName: "infinity").accessibilityLabel("Until you turn it off") }
                    .help("Until you turn it off")
                ForEach(PlanStep.presets, id: \.self) { duration in
                    preset(.duration(duration)) { Text(AwakeFormat.duration(duration)) }
                }
            }
            StepperRow(
                value: AwakeFormat.duration(custom),
                decrease: { custom = PlanStep.shorter(than: custom) },
                increase: { custom = PlanStep.longer(than: custom) },
                start: { start(.duration(custom)) }
            )
        }
    }

    private func preset(_ plan: AwakeSession.Plan, @ViewBuilder label: () -> some View) -> some View {
        Button { start(plan) } label: {
            label().lineLimit(1).minimumScaleFactor(0.8).padding(.horizontal, -6).frame(maxWidth: .infinity)
        }
        .buttonStyle(IslandButtonStyle(isProminent: current == plan))
        .accessibilityAddTraits(current == plan ? .isSelected : [])
    }
}

private struct ClockTimePicker: View {
    let start: (AwakeSession.Plan) -> Void
    @State private var date = PlanStep.firstTime(after: Date())

    var body: some View {
        VStack(spacing: 8) {
            Text("Keep awake until a time in the next 24 hours")
                .font(.system(size: 11))
                .foregroundStyle(IslandPalette.secondary)
                .frame(minHeight: 26)
            StepperRow(
                value: label,
                decrease: { date = PlanStep.earlier(than: date, now: Date()) },
                increase: { date = PlanStep.later(than: date, now: Date()) },
                start: { start(.until(max(date, PlanStep.firstTime(after: Date())))) }
            )
        }
    }

    private var label: String {
        let time = AwakeFormat.time(date)
        return Calendar.current.isDateInToday(date) ? time : String(localized: "\(time) tomorrow")
    }
}

private struct StepperRow: View {
    let value: String
    let decrease: () -> Void
    let increase: () -> Void
    let start: () -> Void

    var body: some View {
        HStack(spacing: 6) {
            Button(action: decrease) { Image(systemName: "minus") }
                .accessibilityLabel("Earlier")
            Text(value)
                .font(.system(size: 13, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(IslandPalette.primary)
                .frame(maxWidth: .infinity)
            Button(action: increase) { Image(systemName: "plus") }
                .accessibilityLabel("Later")
            Button("Start", action: start)
                .padding(.leading, 6)
                .buttonRepeatBehavior(.disabled)
        }
        .buttonStyle(IslandButtonStyle())
        .buttonRepeatBehavior(.enabled)
    }
}

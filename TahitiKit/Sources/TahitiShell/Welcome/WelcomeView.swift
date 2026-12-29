import SwiftUI
import TahitiCore
import TahitiUI

/// Three short steps: how to open the island, what people want it for, and the features that result.
struct WelcomeView: View {
    static let size = CGSize(width: 600, height: 580)

    let model: WelcomeModel
    let finish: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: 0) {
            WelcomeHero(symbolNames: symbolNames)
                .frame(height: model.step == .greeting ? 270 : 118)
            Group {
                switch model.step {
                case .greeting: greeting
                case .interests: InterestsStep(model: model)
                case .features: FeaturesStep(registry: model.settings.registry)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .transition(.opacity)
            footer
        }
        .frame(width: Self.size.width, height: Self.size.height, alignment: .top)
    }

    private var symbolNames: [String] {
        model.step == .greeting
            ? ["sun.horizon.fill", "cup.and.saucer.fill"]
            : model.settings.registry.enabled.map(\.descriptor.symbolName)
    }

    private var greeting: some View {
        VStack(spacing: 10) {
            Text("Welcome to Tahiti")
                .font(.system(size: 30, weight: .bold))
            Text(introduction)
                .font(.title3)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 32)
    }

    private var introduction: LocalizedStringKey {
        let settings = model.settings.preferences.settings
        let shortcut = settings.shortcut?.displayString
        return switch (settings.openTrigger, shortcut) {
        case let (.hover, shortcut?):
            "Rest the pointer on the island at the top of your screen,\nor press \(shortcut)."
        case (.hover, nil):
            "Rest the pointer on the island at the top of your screen to open it."
        case let (.click, shortcut?):
            "Click the island at the top of your screen,\nor press \(shortcut)."
        case (.click, nil):
            "Click the island at the top of your screen to open it."
        }
    }

    private var footer: some View {
        HStack {
            Group {
                if model.step == .greeting {
                    LoginItemCheckbox(loginItem: model.settings.loginItem)
                } else {
                    Button("Back") { move(by: -1) }
                        .controlSize(.large)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            HStack(spacing: 7) {
                ForEach(WelcomeModel.Step.allCases, id: \.self) { step in
                    Circle()
                        .fill(step == model.step ? AnyShapeStyle(.primary) : AnyShapeStyle(.quaternary))
                        .frame(width: 7, height: 7)
                }
            }
            .accessibilityElement()
            .accessibilityLabel("Step \(model.step.rawValue + 1) of \(WelcomeModel.Step.allCases.count)")
            Group {
                if model.step == .features {
                    Button("Open My Island", action: finish)
                } else {
                    Button("Continue") { move(by: 1) }
                }
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .keyboardShortcut(.defaultAction)
            .disabled(!model.canContinue)
            .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .padding(.horizontal, 28)
        .padding(.vertical, 20)
    }

    private func move(by change: Int) {
        withAnimation(reduceMotion ? nil : .smooth(duration: 0.35)) { model.move(by: change) }
    }
}

private struct StepHeading: View {
    let title: LocalizedStringKey
    let detail: LocalizedStringKey

    var body: some View {
        VStack(spacing: 4) {
            Text(title)
                .font(.title2.bold())
            Text(detail)
                .foregroundStyle(.secondary)
        }
        .multilineTextAlignment(.center)
        .padding(.top, 20)
    }
}

private struct InterestsStep: View {
    let model: WelcomeModel

    var body: some View {
        VStack(spacing: 16) {
            StepHeading(
                title: "What would you like it for?", detail: "Choose one or more. Your island changes as you do."
            )
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 2), spacing: 10) {
                ForEach(Array(Interest.allCases.enumerated()), id: \.element) { index, interest in
                    InterestCard(
                        interest: interest, features: features(of: interest),
                        tint: [Color.orange, .red, .blue, .purple, .green, .pink][index % 6],
                        isOn: model.interests.contains(interest)
                    ) {
                        withAnimation(IslandMotion.content) { model.toggle(interest) }
                    }
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 28)
    }

    private func features(of interest: Interest) -> String {
        model.settings.registry.modules.map(\.descriptor)
            .filter { interest.featureIDs.contains($0.id) }
            .map(\.title).formatted(.list(type: .and, width: .narrow))
    }
}

private struct InterestCard: View {
    let interest: Interest
    let features: String
    let tint: Color
    let isOn: Bool
    let toggle: () -> Void

    var body: some View {
        Button(action: toggle) {
            HStack(spacing: 12) {
                SettingsIcon(symbolName: interest.symbolName, tint: tint, size: 34)
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: interest.title)
                        .fontWeight(.semibold)
                    Text(verbatim: features)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                }
                Spacer(minLength: 0)
                Checkmark(isOn: isOn)
            }
            .padding(.horizontal, 12)
            .frame(height: 76)
            .background(.quinary, in: .rect(cornerRadius: 12, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(Color.accentColor, lineWidth: 2)
                    .opacity(isOn ? 1 : 0)
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOn ? [.isToggle, .isSelected] : .isToggle)
    }
}

private struct FeaturesStep: View {
    let registry: ModuleRegistry
    /// Kept while the step is open, so that a row does not jump away from the pointer that turned it off.
    @State private var order: [String] = []

    var body: some View {
        VStack(spacing: 14) {
            StepHeading(
                title: "These are your features", detail: "Add or remove any of them, now or later in Settings."
            )
            ScrollView {
                VStack(spacing: 0) {
                    ForEach(rows) { descriptor in
                        FeatureRow(
                            descriptor: descriptor, tint: registry.tint(for: descriptor.id),
                            isOn: registry.isEnabledBinding(descriptor.id)
                        )
                        if descriptor != rows.last { Divider().padding(.leading, 50) }
                    }
                }
                .background(.quinary, in: .rect(cornerRadius: 12, style: .continuous))
                .padding(.horizontal, 28)
            }
        }
        .onAppear { order = initialOrder }
    }

    private var initialOrder: [String] {
        let all = registry.arranged.map(\.descriptor.id).filter { $0 != HomeModule.id }
        return all.filter { registry.isEnabled($0) } + all.filter { !registry.isEnabled($0) }
    }

    private var rows: [ModuleDescriptor] {
        (order.isEmpty ? initialOrder : order).compactMap { registry.module(id: $0)?.descriptor }
    }
}

private struct FeatureRow: View {
    let descriptor: ModuleDescriptor
    let tint: Color
    @Binding var isOn: Bool

    var body: some View {
        Button {
            withAnimation(IslandMotion.content) { isOn.toggle() }
        } label: {
            HStack(spacing: 12) {
                SettingsIcon(symbolName: descriptor.symbolName, tint: isOn ? tint : .gray, size: 26)
                    .opacity(isOn ? 1 : 0.5)
                VStack(alignment: .leading, spacing: 1) {
                    Text(verbatim: descriptor.title)
                    Text(verbatim: descriptor.summary)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
                Checkmark(isOn: isOn)
            }
            .padding(.horizontal, 12)
            .frame(height: 46)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .help(Text(verbatim: descriptor.summary))
        .accessibilityAddTraits(isOn ? [.isToggle, .isSelected] : .isToggle)
    }
}

private struct Checkmark: View {
    let isOn: Bool

    var body: some View {
        Image(systemName: isOn ? "checkmark.circle.fill" : "circle")
            .font(.system(size: 16))
            .foregroundStyle(isOn ? AnyShapeStyle(.tint) : AnyShapeStyle(.tertiary))
            .accessibilityHidden(true)
    }
}

private struct LoginItemCheckbox: View {
    let loginItem: LoginItem

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Toggle("Open Tahiti at login", isOn: Binding(get: { loginItem.isOn }, set: { loginItem.setOn($0) }))
                .toggleStyle(.checkbox)
            if loginItem.status == .requiresApproval {
                Button("Allow it in System Settings…", action: loginItem.openSystemSettings)
                    .buttonStyle(.link)
                    .font(.caption)
            } else if let message = loginItem.errorMessage {
                Text(verbatim: message)
                    .font(.caption)
                    .foregroundStyle(.orange)
                    .lineLimit(2)
            }
        }
    }
}

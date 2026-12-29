import SwiftUI
import TahitiCore

struct WelcomeView: View {
    static let size = CGSize(width: 580, height: 582)

    let model: SettingsModel
    let finish: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            WelcomeHero()
                .frame(height: 176)
            VStack(spacing: 18) {
                VStack(spacing: 6) {
                    Text("Welcome to Tahiti")
                        .font(.system(size: 26, weight: .bold))
                    Text(introduction)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
                modules
                HStack {
                    LoginItemCheckbox(loginItem: model.loginItem)
                    Spacer()
                    Button("Get Started", action: finish)
                        .buttonStyle(.borderedProminent)
                        .controlSize(.large)
                        .keyboardShortcut(.defaultAction)
                }
            }
            .padding(.horizontal, 32)
            .padding(.top, 22)
            .padding(.bottom, 24)
        }
        .frame(width: Self.size.width, height: Self.size.height, alignment: .top)
    }

    private var introduction: LocalizedStringKey {
        let settings = model.preferences.settings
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

    private var modules: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Choose what goes in it. You can change this at any time in Settings.")
                .font(.callout)
                .foregroundStyle(.secondary)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 3), spacing: 8) {
                ForEach(model.registry.arranged.map(\.descriptor)) { descriptor in
                    ModuleCard(
                        descriptor: descriptor,
                        tint: model.registry.tint(for: descriptor.id),
                        isOn: model.registry.isEnabledBinding(descriptor.id)
                    )
                }
            }
        }
    }
}

private struct ModuleCard: View {
    let descriptor: ModuleDescriptor
    let tint: Color
    @Binding var isOn: Bool

    var body: some View {
        Button {
            isOn.toggle()
        } label: {
            HStack(spacing: 8) {
                SettingsIcon(symbolName: descriptor.symbolName, tint: isOn ? tint : .gray, size: 24)
                    .opacity(isOn ? 1 : 0.5)
                Text(verbatim: descriptor.title)
                    .lineLimit(1)
                    .foregroundStyle(isOn ? .primary : .secondary)
                Spacer(minLength: 0)
                Image(systemName: isOn ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(isOn ? AnyShapeStyle(.tint) : AnyShapeStyle(.tertiary))
            }
            .padding(.horizontal, 10)
            .frame(height: 44)
            .background(.quinary, in: .rect(cornerRadius: 10, style: .continuous))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .help(Text(verbatim: descriptor.summary))
        .accessibilityLabel(Text(verbatim: descriptor.title))
        .accessibilityAddTraits(isOn ? [.isToggle, .isSelected] : .isToggle)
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

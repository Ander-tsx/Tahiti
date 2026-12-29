import SwiftUI
import TahitiCore

struct ModulesSettingsView: View {
    let registry: ModuleRegistry
    @Bindable var preferences: ShellPreferences

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Turn on only what you need. Drag to change the order in the island.")
                .font(.callout)
                .foregroundStyle(.secondary)
                .padding(.horizontal, 4)
            List {
                ForEach(descriptors) { descriptor in
                    row(descriptor)
                }
                .onMove(perform: registry.move)
            }
            .listStyle(.inset)
            .scrollContentBackground(.hidden)
            .background(.quinary.opacity(0.6), in: .rect(cornerRadius: 10, style: .continuous))
            .clipShape(.rect(cornerRadius: 10, style: .continuous))
            Stepper(value: $preferences.settings.tabLimit, in: ShellSettings.tabLimits) {
                Text("Tabs in the island: \(preferences.settings.tabLimit)")
                Text("The first ones on this list. The rest are under All Features.")
            }
            .padding(.horizontal, 4)
        }
        .padding(20)
    }

    private var descriptors: [ModuleDescriptor] {
        registry.arranged.map(\.descriptor)
    }

    private func row(_ descriptor: ModuleDescriptor) -> some View {
        HStack(spacing: 10) {
            SettingsIcon(symbolName: descriptor.symbolName, tint: registry.tint(for: descriptor.id), size: 28)
            VStack(alignment: .leading, spacing: 1) {
                Text(verbatim: descriptor.title)
                Text(verbatim: descriptor.summary)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
            Spacer()
            Toggle(isOn: registry.isEnabledBinding(descriptor.id)) {
                Text(verbatim: descriptor.title)
            }
            .toggleStyle(.switch)
            .controlSize(.mini)
            .labelsHidden()
            Image(systemName: "line.3.horizontal")
                .foregroundStyle(.tertiary)
                .accessibilityHidden(true)
        }
        .padding(.vertical, 5)
        .contextMenu { moveButtons(descriptor) }
        .accessibilityElement(children: .contain)
        .accessibilityActions { moveButtons(descriptor) }
    }

    @ViewBuilder
    private func moveButtons(_ descriptor: ModuleDescriptor) -> some View {
        let index = descriptors.firstIndex(of: descriptor) ?? 0
        Button("Move Up") { registry.move(fromOffsets: [index], toOffset: index - 1) }
            .disabled(index == 0)
        Button("Move Down") { registry.move(fromOffsets: [index], toOffset: index + 2) }
            .disabled(index == descriptors.count - 1)
    }
}

extension ModuleRegistry {
    func isEnabledBinding(_ id: String) -> Binding<Bool> {
        Binding(get: { self.isEnabled(id) }, set: { self.setEnabled($0, id: id) })
    }
}

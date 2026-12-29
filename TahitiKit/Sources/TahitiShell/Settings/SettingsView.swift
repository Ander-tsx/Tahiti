import SwiftUI
import TahitiCore

struct SettingsView: View {
    @Bindable var model: SettingsModel

    var body: some View {
        NavigationSplitView {
            List(selection: $model.page) {
                Section {
                    SettingsRow(title: String(localized: "General"), symbolName: "gearshape.fill", tint: .gray)
                        .tag(SettingsPage.general)
                    SettingsRow(title: String(localized: "Appearance"), symbolName: "paintbrush.fill", tint: .indigo)
                        .tag(SettingsPage.appearance)
                    SettingsRow(title: String(localized: "Features"), symbolName: "square.grid.2x2.fill", tint: .blue)
                        .tag(SettingsPage.modules)
                }
                Section {
                    ForEach(configurable) { descriptor in
                        SettingsRow(
                            title: descriptor.title,
                            symbolName: descriptor.symbolName,
                            tint: model.registry.tint(for: descriptor.id)
                        )
                        .tag(SettingsPage.module(descriptor.id))
                    }
                }
                Section {
                    SettingsRow(title: String(localized: "About"), symbolName: "info", tint: .gray)
                        .tag(SettingsPage.about)
                }
            }
            .navigationSplitViewColumnWidth(200)
            .toolbar(removing: .sidebarToggle)
        } detail: {
            detail
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private var configurable: [ModuleDescriptor] {
        model.registry.arranged.filter { $0.makeSettingsView() != nil }.map(\.descriptor)
    }

    @ViewBuilder private var detail: some View {
        switch model.page ?? .general {
        case .general:
            GeneralSettingsView(model: model)
        case .appearance:
            AppearanceSettingsView(preferences: model.preferences)
        case .modules:
            ModulesSettingsView(registry: model.registry, preferences: model.preferences)
        case let .module(id):
            ModuleSettingsPage(registry: model.registry, id: id)
                .id(id)
        case .about:
            AboutView()
        }
    }
}

struct SettingsRow: View {
    let title: String
    let symbolName: String
    let tint: Color

    var body: some View {
        Label {
            Text(verbatim: title)
        } icon: {
            SettingsIcon(symbolName: symbolName, tint: tint)
        }
    }
}

struct SettingsIcon: View {
    let symbolName: String
    let tint: Color
    var size: CGFloat = 20

    var body: some View {
        Image(systemName: symbolName)
            .resizable()
            .scaledToFit()
            .fontWeight(.medium)
            .foregroundStyle(.white)
            .frame(width: size * 0.62, height: size * 0.62)
            .frame(width: size, height: size)
            .background(tint.gradient, in: .rect(cornerRadius: size * 0.25, style: .continuous))
            .accessibilityHidden(true)
    }
}

private struct ModuleSettingsPage: View {
    let registry: ModuleRegistry
    let id: String

    var body: some View {
        if let module = registry.module(id: id) {
            Group {
                if registry.isEnabled(id) {
                    module.makeSettingsView()
                } else {
                    ContentUnavailableView {
                        Label {
                            Text("\(module.descriptor.title) is turned off")
                        } icon: {
                            Image(systemName: module.descriptor.symbolName)
                        }
                    } description: {
                        Text("Turn it on to show it in the island and change its settings.")
                    } actions: {
                        Button("Turn On") { registry.setEnabled(true, id: id) }
                    }
                }
            }
        }
    }
}

extension ModuleRegistry {
    private static let tints: [Color] = [
        .blue, .pink, .orange, .yellow, .teal, .blue, .indigo, .red, .purple, .green, .mint, .brown, .cyan, .orange,
    ]

    /// Follows the built-in order so that rearranging modules does not change their colors.
    func tint(for id: String) -> Color {
        let index = modules.firstIndex { $0.descriptor.id == id } ?? 0
        return Self.tints[index % Self.tints.count]
    }
}

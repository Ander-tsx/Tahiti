import AppKit
import SwiftUI
import TahitiUI

struct AppearanceSettingsView: View {
    @Bindable private var preferences: ShellPreferences
    private let hasCameraHousing: Bool

    init(
        preferences: ShellPreferences,
        hasCameraHousing: Bool = NSScreen.screens.contains { $0.safeAreaInsets.top > 0 }
    ) {
        self.preferences = preferences
        self.hasCameraHousing = hasCameraHousing
    }

    var body: some View {
        Form {
            Section {
                HStack(spacing: 14) {
                    ForEach(IslandAppearance.Theme.allCases, id: \.self) { theme in
                        ThemeCard(theme: theme, appearance: appearance, isSelected: appearance.theme == theme) {
                            preferences.settings.appearance.theme = theme
                        }
                    }
                }
                .padding(.vertical, 4)
            } footer: {
                if hasCameraHousing {
                    Text(
                        "With a camera notch, the island always attaches to it and keeps its size when closed."
                    )
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            switch appearance.theme {
            case .pill: pillSections
            case .notch: notchSections
            }
            Section("Details") {
                Toggle("Outline", isOn: $preferences.settings.appearance.showsOutline)
                Toggle("Shadow when open", isOn: $preferences.settings.appearance.showsShadow)
            }
            Section {
                Button("Reset Appearance", action: restoreDefaults)
                    .disabled(isDefault)
            }
        }
        .formStyle(.grouped)
    }

    private var appearance: IslandAppearance { preferences.settings.appearance }

    @ViewBuilder private var pillSections: some View {
        let pill = $preferences.settings.appearance.pill
        Section("Closed") {
            AppearanceSlider("Width", value: pill.width, in: PillAppearance.widthRange)
            AppearanceSlider("Height", value: pill.height, in: PillAppearance.heightRange)
            AppearanceSlider("Roundness", value: pill.roundness, in: PillAppearance.roundnessRange, unit: .percent)
            AppearanceSlider("Distance from the top", value: pill.offset, in: PillAppearance.offsetRange)
        }
        Section("Open") {
            AppearanceSlider("Corner radius", value: pill.panelRadius, in: PillAppearance.panelRadiusRange)
        }
    }

    @ViewBuilder private var notchSections: some View {
        let notch = $preferences.settings.appearance.notch
        Section("Closed") {
            AppearanceSlider("Width", value: notch.width, in: NotchAppearance.widthRange)
            AppearanceSlider("Height", value: notch.height, in: NotchAppearance.heightRange)
            AppearanceSlider("Corner radius", value: notch.cornerRadius, in: NotchAppearance.cornerRadiusRange)
            AppearanceSlider("Blend with the edge", value: notch.flare, in: NotchAppearance.flareRange)
        }
        Section("Open") {
            AppearanceSlider("Corner radius", value: notch.panelRadius, in: NotchAppearance.panelRadiusRange)
        }
    }

    private var isDefault: Bool {
        var defaults = IslandAppearance()
        defaults.theme = appearance.theme
        return appearance == defaults
    }

    private func restoreDefaults() {
        let theme = appearance.theme
        preferences.settings.appearance = IslandAppearance()
        preferences.settings.appearance.theme = theme
    }
}

private struct AppearanceSlider: View {
    enum Unit {
        case points, percent
    }

    private let title: LocalizedStringKey
    @Binding private var value: CGFloat
    private let range: ClosedRange<CGFloat>
    private let unit: Unit

    init(_ title: LocalizedStringKey, value: Binding<CGFloat>, in range: ClosedRange<CGFloat>, unit: Unit = .points) {
        self.title = title
        _value = value
        self.range = range
        self.unit = unit
    }

    var body: some View {
        LabeledContent(title) {
            HStack(spacing: 10) {
                Slider(value: rounded, in: range) { Text(title) }
                    .labelsHidden()
                    .frame(width: 190)
                Text(verbatim: label)
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
                    .frame(width: 48, alignment: .trailing)
            }
        }
    }

    /// Whole points and percentages, without the tick marks that a stepped slider draws.
    private var rounded: Binding<CGFloat> {
        let scale: CGFloat = unit == .percent ? 100 : 1
        return Binding(get: { value }, set: { value = ($0 * scale).rounded() / scale })
    }

    private var label: String {
        switch unit {
        case .points: "\(Int(value)) pt"
        case .percent: Double(value).formatted(.percent.precision(.fractionLength(0)))
        }
    }
}

private struct ThemeCard: View {
    /// Small enough for the widest notch to fit in the card.
    private static let previewScale: CGFloat = 0.6

    let theme: IslandAppearance.Theme
    let appearance: IslandAppearance
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 8) {
                Color.clear
                    .frame(height: 92)
                    .overlay(alignment: .top) {
                        preview
                            .frame(width: 400, height: 92 / Self.previewScale)
                            .scaleEffect(Self.previewScale, anchor: .top)
                    }
                    .clipShape(.rect(cornerRadius: 10, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .strokeBorder(
                                isSelected ? Color.accentColor : .primary.opacity(0.12), lineWidth: isSelected ? 3 : 1
                            )
                    }
                Text(title)
                    .font(.callout.weight(isSelected ? .semibold : .regular))
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var title: LocalizedStringKey {
        switch theme {
        case .pill: "Pill"
        case .notch: "Notch"
        }
    }

    /// The closed island at the top of a small desktop.
    private var preview: some View {
        let screen = ScreenInfo(
            id: 0, frame: CGRect(x: 0, y: 0, width: 1440, height: 900), isBuiltIn: false, menuBarHeight: 24
        )
        var appearance = appearance
        appearance.theme = theme
        let geometry = IslandGeometry(screen: screen, appearance: appearance)
        let layout = geometry.layout(for: .idle)
        let shape = IslandShape(layout: layout, isAttached: geometry.isAttached)
        return ZStack(alignment: .top) {
            LinearGradient(
                colors: [Color(red: 0.36, green: 0.60, blue: 0.90), Color(red: 0.93, green: 0.72, blue: 0.62)],
                startPoint: .top, endPoint: .bottom
            )
            Color.white.opacity(0.3).frame(height: screen.menuBarHeight)
            shape
                .fill(.black)
                .overlay { if appearance.showsOutline { shape.stroke(IslandPalette.hairline, lineWidth: 1) } }
                .frame(width: layout.size.width, height: layout.size.height)
                .padding(.top, layout.topInset)
        }
    }
}

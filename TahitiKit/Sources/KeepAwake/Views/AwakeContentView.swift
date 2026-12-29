import SwiftUI
import TahitiUI

struct AwakeContentView: View {
    @Bindable var module: KeepAwakeModule

    private var controller: AwakeController { module.controller }

    var body: some View {
        HStack(spacing: IslandMetrics.spacing) {
            AwakeStatusCard(session: controller.session) { controller.toggle() }
                .frame(width: 172)
            VStack(spacing: 8) {
                SessionPicker(session: controller.session, apps: controller.apps) { controller.start($0) }
                footer
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onAppear { controller.closedLid.refresh() }
    }

    @ViewBuilder private var footer: some View {
        if controller.needsSleepRestored {
            SleepRestoreBanner(isPending: controller.closedLid.isPending) { controller.closedLid.restore() }
        } else {
            HStack(spacing: 8) {
                OptionChip(
                    title: "Keep display on", symbolName: "display", isOn: module.settings.keepsDisplayOn
                ) { module.settings.keepsDisplayOn.toggle() }
                    .help("When off, the display can sleep while your Mac keeps working")
                if module.settings.allowsClosedLid {
                    OptionChip(
                        title: "Lid closed", symbolName: "laptopcomputer", isOn: controller.closedLid.isEngaged
                    ) { controller.toggleClosedLid() }
                        .disabled(controller.closedLid.isPending)
                        .help("Stay awake with the lid closed. Asks for an administrator password on and off.")
                }
            }
        }
    }
}

private struct OptionChip: View {
    let title: LocalizedStringKey
    let symbolName: String
    let isOn: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: symbolName)
                    .foregroundStyle(isOn ? IslandPalette.accentTint : IslandPalette.secondary)
                Text(title)
                Spacer(minLength: 0)
                Image(systemName: isOn ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(isOn ? IslandPalette.accentTint : IslandPalette.tertiary)
            }
            .frame(maxWidth: .infinity, minHeight: 32)
        }
        .buttonStyle(IslandButtonStyle())
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

private struct SleepRestoreBanner: View {
    let isPending: Bool
    let restore: () -> Void

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(IslandPalette.warm)
            Text("Your Mac can’t sleep yet, even with the lid closed.")
                .font(.system(size: 11))
                .foregroundStyle(IslandPalette.primary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            Button(isPending ? "Waiting…" : "Allow Sleep", action: restore)
                .buttonStyle(IslandButtonStyle(isProminent: true))
                .disabled(isPending)
                .help("Asks for an administrator password")
        }
        .padding(.leading, 10)
        .padding(.trailing, 4)
        .frame(height: 34)
        .background(
            IslandPalette.warm.opacity(0.16), in: .rect(cornerRadius: IslandMetrics.controlRadius, style: .continuous)
        )
    }
}

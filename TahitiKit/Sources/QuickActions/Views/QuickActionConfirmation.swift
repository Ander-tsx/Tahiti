import SwiftUI
import TahitiUI

/// Shown for system actions that can't be undone. Emptying the Trash is the only one.
struct QuickActionConfirmation: View {
    let action: QuickAction
    let confirm: () -> Void
    let cancel: () -> Void

    var body: some View {
        VStack(spacing: 14) {
            VStack(spacing: 6) {
                Image(systemName: "trash.fill")
                    .font(.system(size: 24))
                    .foregroundStyle(IslandPalette.warm)
                Text("Empty the Trash?")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(IslandPalette.primary)
                Text("Everything in it will be permanently deleted. You can’t undo this.")
                    .font(.system(size: 11))
                    .foregroundStyle(IslandPalette.secondary)
            }
            HStack(spacing: 10) {
                Button("Cancel", action: cancel)
                    .buttonStyle(IslandButtonStyle())
                    .keyboardShortcut(.cancelAction)
                Button("Empty Trash", action: confirm)
                    .buttonStyle(IslandButtonStyle(isProminent: true))
            }
        }
        .accessibilityElement(children: .contain)
        .transition(.opacity)
    }
}

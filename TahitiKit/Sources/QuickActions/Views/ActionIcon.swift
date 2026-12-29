import AppKit
import SwiftUI

/// The real icon of an app or file, or a symbol on a colored tile.
struct ActionIcon: View {
    let target: ActionTarget
    let symbolName: String?
    let tint: ActionTint
    let size: CGFloat

    init(_ action: QuickAction, size: CGFloat) {
        self.init(
            target: action.target, symbolName: action.customSymbolName, tint: action.tint, size: size
        )
    }

    init(target: ActionTarget, symbolName: String?, tint: ActionTint, size: CGFloat) {
        self.target = target
        self.symbolName = symbolName
        self.tint = tint
        self.size = size
    }

    var body: some View {
        if symbolName == nil, let file = target.file {
            Image(nsImage: NSWorkspace.shared.icon(forFile: file.path))
                .resizable()
                .frame(width: size, height: size)
        } else {
            Image(systemName: symbolName ?? target.defaultSymbolName)
                .font(.system(size: size * 0.42, weight: .semibold))
                .foregroundStyle(.white)
                // App icons include a margin, so the tile leaves the same one.
                .frame(width: size * 0.82, height: size * 0.82)
                .background(tint.color.gradient, in: .rect(cornerRadius: size * 0.2, style: .continuous))
                .frame(width: size, height: size)
        }
    }
}

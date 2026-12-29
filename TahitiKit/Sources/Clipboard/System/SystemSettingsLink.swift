import Foundation

enum SystemSettingsLink {
    static let pasteboard = pane("Privacy_Pasteboard")
    static let accessibility = pane("Privacy_Accessibility")

    /// An unknown anchor still opens Privacy & Security.
    private static func pane(_ anchor: String) -> URL {
        URL(string: "x-apple.systempreferences:com.apple.settings.PrivacySecurity.extension?\(anchor)")
            ?? URL(filePath: "/System/Applications/System Settings.app")
    }
}

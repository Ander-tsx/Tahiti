import AppKit

struct WindowSnapshot: Equatable, Sendable {
    var layer: Int
    /// Global display coordinates, with the origin at the top left of the primary screen.
    var bounds: CGRect
}

struct FullScreenDetector {
    /// Whether an ordinary window may cover the menu bar strip because the user hides the menu bar.
    var menuBarAutoHides: Bool
    var isActiveAppFullScreen: Bool

    /// Regular windows cannot cover the menu bar, so one spanning the whole height means full screen or Split View.
    func isFullScreen(_ screen: ScreenInfo, primaryHeight: CGFloat, windows: [WindowSnapshot]) -> Bool {
        guard isActiveAppFullScreen || (screen.notch == nil && !menuBarAutoHides) else { return false }
        let top = primaryHeight - screen.frame.maxY
        return windows.contains { window in
            window.layer == 0
                && window.bounds.minX >= screen.frame.minX
                && window.bounds.maxX <= screen.frame.maxX
                && window.bounds.minY <= top + screen.safeAreaTop
                && window.bounds.maxY >= top + screen.frame.height
        }
    }
}

extension FullScreenDetector {
    @MainActor
    static func isFullScreen(_ screen: ScreenInfo) -> Bool {
        let detector = FullScreenDetector(
            menuBarAutoHides: UserDefaults.standard.bool(forKey: "_HIHideMenuBar"),
            isActiveAppFullScreen: NSApp.currentSystemPresentationOptions.contains(.fullScreen)
        )
        let primaryHeight = NSScreen.screens.first?.frame.maxY ?? screen.frame.maxY
        return detector.isFullScreen(screen, primaryHeight: primaryHeight, windows: visibleWindows())
    }

    private static func visibleWindows() -> [WindowSnapshot] {
        let options: CGWindowListOption = [.optionOnScreenOnly, .excludeDesktopElements]
        let windows = CGWindowListCopyWindowInfo(options, kCGNullWindowID) as? [[CFString: Any]] ?? []
        return windows.compactMap { window in
            guard
                let layer = window[kCGWindowLayer] as? Int,
                let alpha = window[kCGWindowAlpha] as? Double, alpha > 0,
                let dictionary = window[kCGWindowBounds] as? NSDictionary,
                let bounds = CGRect(dictionaryRepresentation: dictionary)
            else { return nil }
            return WindowSnapshot(layer: layer, bounds: bounds)
        }
    }
}

import AppKit

extension NSScreen {
    var info: ScreenInfo {
        let key = NSDeviceDescriptionKey("NSScreenNumber")
        let id = deviceDescription[key] as? CGDirectDisplayID ?? 0
        return ScreenInfo(
            id: id,
            frame: frame,
            isBuiltIn: CGDisplayIsBuiltin(id) != 0,
            menuBarHeight: frame.maxY - visibleFrame.maxY,
            safeAreaTop: safeAreaInsets.top,
            leadingAreaWidth: auxiliaryTopLeftArea?.width,
            trailingAreaWidth: auxiliaryTopRightArea?.width
        )
    }
}

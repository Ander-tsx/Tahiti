import AppKit
import SwiftUI

/// Renders a view offscreen for visual review. Writes only when TAHITI_SNAPSHOTS names a directory.
@MainActor
public func snapshot(_ view: some View, size: CGSize, name: String, background: Color = .black) throws {
    guard let directory = ProcessInfo.processInfo.environment["TAHITI_SNAPSHOTS"] else { return }
    let hosting = NSHostingView(rootView: view.frame(width: size.width, height: size.height).background(background))
    hosting.frame = CGRect(origin: .zero, size: size)
    let window = NSWindow(contentRect: hosting.frame, styleMask: .borderless, backing: .buffered, defer: false)
    window.isReleasedWhenClosed = false
    window.appearance = NSAppearance(named: .darkAqua)
    window.contentView = hosting
    hosting.layoutSubtreeIfNeeded()
    RunLoop.main.run(until: Date().addingTimeInterval(0.3))
    guard let bitmap = hosting.bitmapImageRepForCachingDisplay(in: hosting.bounds) else { return }
    hosting.cacheDisplay(in: hosting.bounds, to: bitmap)
    let url = URL(fileURLWithPath: directory, isDirectory: true)
    try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    try bitmap.representation(using: .png, properties: [:])?.write(to: url.appendingPathComponent("\(name).png"))
}

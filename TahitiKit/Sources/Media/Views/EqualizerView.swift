import AppKit
import SwiftUI

struct EqualizerView: View {
    let isPlaying: Bool
    let tint: ArtworkTint

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        EqualizerBars(isAnimating: isPlaying && !reduceMotion, color: NSColor(tint.color))
            .frame(width: EqualizerLayerView.size.width, height: EqualizerLayerView.size.height)
            .opacity(isPlaying ? 1 : 0.55)
            .accessibilityElement()
            .accessibilityLabel(isPlaying ? "Playing" : "Paused")
    }
}

private struct EqualizerBars: NSViewRepresentable {
    let isAnimating: Bool
    let color: NSColor

    func makeNSView(context _: Context) -> EqualizerLayerView { EqualizerLayerView() }

    func updateNSView(_ view: EqualizerLayerView, context _: Context) {
        view.color = color
        view.isAnimating = isAnimating
    }
}

/// Core Animation runs the bars in the window server, so they cost the app no CPU time.
final class EqualizerLayerView: NSView {
    static let size = CGSize(width: 18, height: 14)

    private static let barWidth: CGFloat = 3
    private static let animationKey = "level"
    private static let levels: [[Double]] = [
        [0.35, 0.8, 0.5, 0.95, 0.35],
        [0.7, 0.4, 1, 0.55, 0.7],
        [0.5, 0.9, 0.35, 0.75, 0.5],
        [0.8, 0.45, 0.7, 0.35, 0.8],
    ]
    private static let durations: [CFTimeInterval] = [1.9, 1.6, 2.1, 1.7]
    private static let restingLevel = 0.35

    private let bars = levels.map { _ in CALayer() }

    var color = NSColor.white {
        didSet { bars.forEach { $0.backgroundColor = color.cgColor } }
    }

    var isAnimating = false {
        didSet { if isAnimating != oldValue { updateAnimations() } }
    }

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        let spacing = (Self.size.width - Self.barWidth) / CGFloat(bars.count - 1)
        for (index, bar) in bars.enumerated() {
            bar.bounds = CGRect(x: 0, y: 0, width: Self.barWidth, height: Self.size.height * Self.restingLevel)
            bar.position = CGPoint(x: Self.barWidth / 2 + CGFloat(index) * spacing, y: Self.size.height / 2)
            bar.cornerRadius = Self.barWidth / 2
            layer?.addSublayer(bar)
        }
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { nil }

    /// Layers lose their animations when they leave a window.
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        updateAnimations()
    }

    private func updateAnimations() {
        for (index, bar) in bars.enumerated() {
            bar.removeAnimation(forKey: Self.animationKey)
            guard isAnimating, window != nil else { continue }
            let animation = CAKeyframeAnimation(keyPath: "bounds.size.height")
            animation.values = Self.levels[index].map { $0 * Self.size.height }
            animation.calculationMode = .cubic
            animation.duration = Self.durations[index]
            animation.repeatCount = .infinity
            bar.add(animation, forKey: Self.animationKey)
        }
    }
}

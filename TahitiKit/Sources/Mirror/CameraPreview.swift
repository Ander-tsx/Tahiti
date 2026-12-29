import AppKit
import SwiftUI

struct CameraPreview: NSViewRepresentable {
    let layer: CALayer
    let zoom: Double
    let cornerRadius: CGFloat
    let cornerStyle: RoundedCornerStyle

    func makeNSView(context _: Context) -> CameraPreviewView {
        CameraPreviewView(previewLayer: layer)
    }

    func updateNSView(_ view: CameraPreviewView, context _: Context) {
        view.zoom = zoom
        view.layer?.cornerRadius = cornerRadius
        view.layer?.cornerCurve = cornerStyle == .circular ? .circular : .continuous
    }
}

final class CameraPreviewView: NSView {
    private let previewLayer: CALayer
    var zoom = 1.0 {
        didSet { needsLayout = true }
    }

    init(previewLayer: CALayer) {
        self.previewLayer = previewLayer
        super.init(frame: .zero)
        wantsLayer = true
        layer?.masksToBounds = true
        layer?.addSublayer(previewLayer)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { nil }

    override func layout() {
        super.layout()
        // There is a single layer, which a newer preview may have taken.
        guard previewLayer.superlayer === layer else { return }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        previewLayer.frame = bounds.insetBy(
            dx: bounds.width * (1 - zoom) / 2, dy: bounds.height * (1 - zoom) / 2
        )
        CATransaction.commit()
    }
}

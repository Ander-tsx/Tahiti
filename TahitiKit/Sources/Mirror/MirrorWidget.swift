import SwiftUI
import TahitiUI

/// Home opens many times a day, so here the camera waits for a click instead of starting by itself.
struct MirrorWidget: View {
    let controller: MirrorController
    @State private var isOn = false

    var body: some View {
        if isOn {
            LiveMirror(controller: controller)
                .overlay(alignment: .topTrailing) {
                    Button("Turn Off Camera", systemImage: "xmark") { isOn = false }
                        .buttonStyle(IslandIconButtonStyle(
                            size: CGSize(width: 24, height: 24), tint: IslandPalette.primary,
                            background: .black.opacity(0.6)
                        ))
                        .font(.system(size: 10, weight: .bold))
                        .help("Turn Off Camera")
                        .padding(6)
                }
        } else {
            Button(action: turnOn) {
                WidgetMessage(symbolName: "web.camera", title: "See yourself")
            }
            .buttonStyle(.plain)
            .help("Turns on the camera until you close the island")
        }
    }

    private func turnOn() {
        Task {
            if !controller.isAuthorized { await controller.allowAccess() }
            isOn = controller.isAuthorized
        }
    }
}

struct LiveMirror: View {
    let controller: MirrorController

    var body: some View {
        ZStack {
            switch controller.status {
            case .running:
                CameraPreview(
                    layer: controller.camera.previewLayer, zoom: controller.settings.zoom,
                    cornerRadius: IslandMetrics.cardRadius, cornerStyle: .continuous
                )
                .transition(.opacity)
                .accessibilityLabel("Mirror")
            case .off, .starting:
                ProgressView().controlSize(.small).tint(.white)
            case .noCamera:
                WidgetMessage(symbolName: "web.camera", title: "No camera found")
            case .failed:
                Button(action: controller.retry) {
                    WidgetMessage(symbolName: "exclamationmark.triangle", title: "The camera could not start")
                }
                .buttonStyle(.plain)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .animation(IslandMotion.content, value: controller.status)
        .onVisibilityChange { id, isVisible in
            isVisible ? controller.viewAppeared(id) : controller.viewDisappeared(id)
        }
    }
}

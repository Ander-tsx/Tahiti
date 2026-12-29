import SwiftUI
import TahitiUI

struct MirrorView: View {
    let controller: MirrorController
    @State private var id = UUID()

    var body: some View {
        Group {
            if controller.access == .authorized {
                HStack(spacing: 20) {
                    MirrorStage(controller: controller).frame(width: 327)
                    MirrorControls(controller: controller)
                }
            } else {
                MirrorAccessView(controller: controller)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onAppear { controller.viewAppeared(id) }
        .onDisappear { controller.viewDisappeared(id) }
    }
}

private struct MirrorStage: View {
    let controller: MirrorController
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        switch controller.status {
        case .off, .starting, .running: preview
        case .noCamera:
            IslandEmptyState(
                symbolName: "web.camera",
                title: "No camera found",
                message: "Connect a camera or bring your iPhone close to use it here."
            )
            .islandCard()
        case .failed:
            VStack(spacing: 0) {
                IslandEmptyState(
                    symbolName: "exclamationmark.triangle",
                    title: "The camera could not start",
                    message: "It may be disconnected or in use."
                )
                Button("Try Again", action: controller.retry).buttonStyle(IslandButtonStyle(isProminent: true))
            }
            .padding(.bottom, 18)
            .islandCard()
        }
    }

    private var preview: some View {
        let shape = controller.settings.shape
        let radius = shape == .circle ? IslandMetrics.contentSize.height / 2 : 20
        // A continuous curve at full radius is visibly not a circle.
        let style = shape == .circle ? RoundedCornerStyle.circular : .continuous
        return ZStack {
            RoundedRectangle(cornerRadius: radius, style: style).fill(IslandPalette.fill)
            if controller.status == .running {
                CameraPreview(
                    layer: controller.camera.previewLayer,
                    zoom: controller.settings.zoom,
                    cornerRadius: radius,
                    cornerStyle: style
                )
                .transition(.opacity)
                .accessibilityLabel("Mirror")
            } else {
                ProgressView().controlSize(.small).tint(.white)
            }
        }
        .frame(width: shape == .wide ? nil : IslandMetrics.contentSize.height)
        .animation(reduceMotion ? nil : IslandMotion.content, value: controller.status)
        .animation(reduceMotion ? nil : IslandMotion.content, value: shape)
    }
}

private struct MirrorAccessView: View {
    let controller: MirrorController

    var body: some View {
        VStack(spacing: 0) {
            switch controller.access {
            case .notDetermined:
                IslandEmptyState(
                    symbolName: "web.camera",
                    title: "Check how you look",
                    message: "The camera runs only while the mirror is open. Nothing is recorded."
                )
                button("Allow Camera Access")
            case .restricted:
                IslandEmptyState(
                    symbolName: "lock",
                    title: "The camera is restricted",
                    message: "A profile or Screen Time prevents access on this Mac."
                )
                button("Open System Settings")
            case .denied, .authorized:
                IslandEmptyState(
                    symbolName: "video.slash",
                    title: "Camera access is off",
                    message: "Turn on Tahiti in Privacy & Security, Camera."
                )
                button("Open System Settings")
            }
        }
        .padding(.bottom, 22)
    }

    private func button(_ title: LocalizedStringKey) -> some View {
        Button(title) {
            Task { await controller.allowAccess() }
        }
        .buttonStyle(IslandButtonStyle(isProminent: true))
    }
}

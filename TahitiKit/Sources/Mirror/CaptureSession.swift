import AVFoundation
import os

/// Owns the capture session on a private queue, because starting and stopping it blocks.
final class CaptureSession: Sendable {
    nonisolated(unsafe) let session = AVCaptureSession()
    private let queue = DispatchQueue(label: "app.tahiti.mirror", qos: .userInitiated)
    /// Identifies the latest request so a start overtaken by a stop never turns the camera on.
    private let request = OSAllocatedUnfairLock(initialState: 0)

    func start(deviceID: String) async -> Bool {
        let number = advance()
        return await withCheckedContinuation { continuation in
            queue.async { [self] in
                guard isLatest(number), configure(deviceID: deviceID), isLatest(number) else {
                    return continuation.resume(returning: false)
                }
                session.startRunning()
                continuation.resume(returning: session.isRunning && isLatest(number))
            }
        }
    }

    func stop() {
        _ = advance()
        queue.async { [self] in
            session.stopRunning()
            session.inputs.forEach(session.removeInput)
        }
    }

    private func advance() -> Int {
        request.withLock { number in
            number += 1
            return number
        }
    }

    private func isLatest(_ number: Int) -> Bool {
        request.withLock { $0 == number }
    }

    private func configure(deviceID: String) -> Bool {
        session.beginConfiguration()
        defer { session.commitConfiguration() }
        session.inputs.forEach(session.removeInput)
        guard let device = AVCaptureDevice(uniqueID: deviceID),
              let input = try? AVCaptureDeviceInput(device: device),
              session.canAddInput(input)
        else { return false }
        session.addInput(input)
        for connection in session.connections where connection.isVideoMirroringSupported {
            connection.automaticallyAdjustsVideoMirroring = false
            connection.isVideoMirrored = true
        }
        return true
    }
}

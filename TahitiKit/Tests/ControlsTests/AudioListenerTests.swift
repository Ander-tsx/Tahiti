@testable import Controls
import CoreAudio
import XCTest

@MainActor
final class AudioListenerTests: XCTestCase {
    /// A private aggregate device is visible only to this process, so creating one is a harmless change to observe.
    func testListenersAreRemoved() throws {
        var count = 0
        let observer = HardwareSignal.audio.observe { count += 1 }
        defer { NotificationCenter.default.removeObserver(observer) }
        let output = CoreAudioOutput()

        output.start {}
        try changeDevices()
        XCTAssertGreaterThan(count, 0)

        output.stop()
        count = 0
        try changeDevices()
        XCTAssertEqual(count, 0)
    }

    private func changeDevices() throws {
        let description: [String: Any] = [
            kAudioAggregateDeviceUIDKey: "app.tahiti.tests.\(UUID().uuidString)",
            kAudioAggregateDeviceNameKey: "Tahiti Tests",
            kAudioAggregateDeviceIsPrivateKey: 1,
        ]
        var id = AudioObjectID(kAudioObjectUnknown)
        guard AudioHardwareCreateAggregateDevice(description as CFDictionary, &id) == noErr else {
            throw XCTSkip("Core Audio is not available")
        }
        AudioHardwareDestroyAggregateDevice(id)
        RunLoop.main.run(until: Date() + 0.3)
    }
}

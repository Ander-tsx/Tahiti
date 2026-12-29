import Foundation
import Observation

enum ControlsChange: Equatable {
    case volume(level: Double, isMuted: Bool)
    case brightness(level: Double)
}

/// Mirrors the current output device and display, and reports changes that were made elsewhere.
@MainActor
@Observable
final class ControlsModel {
    private(set) var devices: [OutputDevice] = []
    private(set) var currentDeviceID: UInt32?
    private(set) var volume: Double?
    private(set) var isMuted: Bool?
    private(set) var brightness: Double?

    @ObservationIgnored var onExternalChange: (ControlsChange) -> Void = { _ in }
    @ObservationIgnored private let audio: any AudioOutputControlling
    @ObservationIgnored private let display: any BrightnessControlling
    @ObservationIgnored private let now: () -> ContinuousClock.Instant
    @ObservationIgnored private var volumeQuietUntil: ContinuousClock.Instant?
    @ObservationIgnored private var brightnessFilter = BrightnessFilter()

    init(
        audio: any AudioOutputControlling,
        display: any BrightnessControlling,
        now: @escaping () -> ContinuousClock.Instant = { .now }
    ) {
        self.audio = audio
        self.display = display
        self.now = now
    }

    var currentDevice: OutputDevice? { devices.first { $0.id == currentDeviceID } }

    func activate() {
        audio.start { [weak self] in self?.audioChanged() }
        display.start { [weak self] in self?.brightnessChanged() }
        readAudio()
        brightness = display.brightness
        brightnessFilter.reset(to: brightness)
    }

    func deactivate() {
        audio.stop()
        display.stop()
    }

    func setVolume(_ value: Double) {
        guard volume != nil else { return }
        let value = value.clampedToUnit
        ignoreEcho()
        volume = value
        audio.setVolume(value)
        if isMuted == true, value > 0 { setMuted(false) }
    }

    func setMuted(_ value: Bool) {
        guard isMuted != nil else { return }
        ignoreEcho()
        isMuted = value
        audio.setMuted(value)
    }

    func select(_ device: OutputDevice) {
        audio.select(device.id)
    }

    func setBrightness(_ value: Double) {
        guard brightness != nil else { return }
        let value = value.clampedToUnit
        brightness = value
        brightnessFilter.ignoreChanges(from: now(), level: value)
        display.setBrightness(value)
    }

    private func readAudio() {
        devices = audio.devices
        currentDeviceID = audio.currentDeviceID
        volume = audio.volume
        isMuted = audio.isMuted
    }

    private func audioChanged() {
        let old = (device: currentDeviceID, volume: volume, isMuted: isMuted)
        readAudio()
        if old.device != currentDeviceID {
            // A device that has just connected often restores its own volume a moment later.
            volumeQuietUntil = now() + .seconds(1)
            return
        }
        guard let level = volume, let oldLevel = old.volume else { return }
        let isSameLevel = abs(level - oldLevel) < 0.001
        guard !isSameLevel || old.isMuted != isMuted, !isVolumeQuiet else { return }
        onExternalChange(.volume(level: level, isMuted: isMuted == true))
    }

    private var isVolumeQuiet: Bool {
        volumeQuietUntil.map { now() < $0 } ?? false
    }

    /// Devices report our own writes back shortly afterwards, sometimes rounded.
    private func ignoreEcho() {
        volumeQuietUntil = now() + .milliseconds(400)
    }

    private func brightnessChanged() {
        let old = brightness
        brightness = display.brightness
        guard let level = brightness, old != nil else { return brightnessFilter.reset(to: brightness) }
        if brightnessFilter.isDeliberate(level, at: now()) { onExternalChange(.brightness(level: level)) }
    }
}

extension Double {
    var clampedToUnit: Double { min(max(self, 0), 1) }
}

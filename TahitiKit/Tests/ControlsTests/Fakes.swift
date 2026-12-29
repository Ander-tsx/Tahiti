@testable import Controls
import Foundation
import TahitiCore
import TahitiUI

final class FakeAudio: AudioOutputControlling {
    static let speakers = OutputDevice(id: 1, name: "MacBook Pro Speakers", symbolName: "laptopcomputer")
    static let airPods = OutputDevice(id: 2, name: "AirPods Pro", symbolName: "airpodspro")
    static let display = OutputDevice(id: 3, name: "Studio Display with a very long name", symbolName: "display")

    var devices = [speakers, airPods, display]
    var currentDeviceID: UInt32? = 1
    var volume: Double? = 0.5
    var isMuted: Bool? = false
    private(set) var isRunning = false
    private var onChange: (@MainActor () -> Void)?

    func setVolume(_ volume: Double) {
        self.volume = (volume * 64).rounded() / 64
        onChange?()
    }

    func setMuted(_ isMuted: Bool) {
        self.isMuted = isMuted
        onChange?()
    }

    func select(_ id: UInt32) {
        currentDeviceID = id
        volume = 0.2
        onChange?()
    }

    func start(onChange: @escaping @MainActor () -> Void) {
        isRunning = true
        self.onChange = onChange
    }

    func stop() {
        isRunning = false
        onChange = nil
    }
}

final class FakeDisplay: BrightnessControlling {
    var brightness: Double? = 0.7
    private var onChange: (@MainActor () -> Void)?

    func setBrightness(_ brightness: Double) {
        self.brightness = brightness
        onChange?()
    }

    func start(onChange: @escaping @MainActor () -> Void) { self.onChange = onChange }
    func stop() { onChange = nil }
}

@MainActor
final class Harness {
    let audio = FakeAudio()
    let display = FakeDisplay()
    var now = ContinuousClock.now
    let context: ModuleContext
    private(set) lazy var model = ControlsModel(audio: audio, display: display) { [unowned self] in now }
    private(set) lazy var module = ControlsModule(context: context, model: model)

    init() throws {
        guard let defaults = UserDefaults(suiteName: "ControlsTests.\(UUID().uuidString)") else {
            throw CocoaError(.fileNoSuchFile)
        }
        context = ModuleContext(
            preferences: PreferencesStore(defaults: defaults), notices: NoticeCenter(), hotKeys: HotKeyCenter(),
            island: IslandState(), storageDirectory: FileManager.default.temporaryDirectory
        )
    }

    var notice: Notice? { context.notices.current }
}

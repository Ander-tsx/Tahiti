import AppKit

final class BuiltInDisplay: BrightnessControlling {
    private nonisolated static let didChange = Notification.Name("TahitiBuiltInDisplayBrightnessDidChange")

    private let services: DisplayServices?
    private var displayID: CGDirectDisplayID?
    private var observers: [any NSObjectProtocol] = []

    init(services: DisplayServices? = DisplayServices()) {
        self.services = services
    }

    var brightness: Double? {
        displayID.flatMap { services?.brightness(of: $0) }
    }

    func setBrightness(_ brightness: Double) {
        guard let displayID else { return }
        services?.setBrightness(brightness, of: displayID)
    }

    func start(onChange: @escaping @MainActor () -> Void) {
        stop()
        guard services != nil else { return }
        let center = NotificationCenter.default
        observers = [
            center.addObserver(forName: Self.didChange, object: nil, queue: .main) { _ in
                MainActor.assumeIsolated(onChange)
            },
            center.addObserver(
                forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main
            ) { [weak self] _ in
                MainActor.assumeIsolated {
                    self?.updateDisplay()
                    onChange()
                }
            },
        ]
        updateDisplay()
    }

    func stop() {
        observers.forEach(NotificationCenter.default.removeObserver)
        observers = []
        observe(nil)
    }

    private func updateDisplay() {
        let display = Self.findBuiltInDisplay()
        if display != displayID { observe(display) }
    }

    private func observe(_ display: CGDirectDisplayID?) {
        if let displayID { services?.stopObserving(displayID) }
        displayID = display
        guard let display else { return }
        _ = services?.observe(display) { _, _, _, _, _ in
            NotificationCenter.default.post(name: BuiltInDisplay.didChange, object: nil)
        }
    }

    private static func findBuiltInDisplay() -> CGDirectDisplayID? {
        var displays = [CGDirectDisplayID](repeating: 0, count: 16)
        var count: UInt32 = 0
        guard CGGetOnlineDisplayList(UInt32(displays.count), &displays, &count) == .success else { return nil }
        return displays.prefix(Int(count)).first { CGDisplayIsBuiltin($0) != 0 }
    }
}

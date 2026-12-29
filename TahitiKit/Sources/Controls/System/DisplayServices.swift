import CoreGraphics
import Foundation

/// The private framework behind the brightness keys. macOS has no public equivalent for built-in displays, so every
/// symbol is looked up at run time and brightness stays unavailable when one is missing.
struct DisplayServices {
    typealias Callback = @Sendable @convention(c) (
        OpaquePointer?, UnsafeMutableRawPointer?, CFString?, UnsafeRawPointer?, CFDictionary?
    ) -> Void
    private typealias CanChange = @convention(c) (CGDirectDisplayID) -> Bool
    private typealias Get = @convention(c) (CGDirectDisplayID, UnsafeMutablePointer<Float>) -> Int32
    private typealias Set = @convention(c) (CGDirectDisplayID, Float) -> Int32
    private typealias Register = @convention(c) (CGDirectDisplayID, UnsafeMutableRawPointer?, Callback) -> Int32
    private typealias Unregister = @convention(c) (CGDirectDisplayID, UnsafeMutableRawPointer?) -> Int32

    private let canChange: CanChange
    private let get: Get
    private let set: Set
    private let register: Register
    private let unregister: Unregister

    init?(path: String = "/System/Library/PrivateFrameworks/DisplayServices.framework/DisplayServices") {
        guard
            let library = dlopen(path, RTLD_LAZY),
            let canChange = dlsym(library, "DisplayServicesCanChangeBrightness"),
            let get = dlsym(library, "DisplayServicesGetBrightness"),
            let set = dlsym(library, "DisplayServicesSetBrightness"),
            let register = dlsym(library, "DisplayServicesRegisterForBrightnessChangeNotifications"),
            let unregister = dlsym(library, "DisplayServicesUnregisterForBrightnessChangeNotifications")
        else { return nil }
        self.canChange = unsafeBitCast(canChange, to: CanChange.self)
        self.get = unsafeBitCast(get, to: Get.self)
        self.set = unsafeBitCast(set, to: Set.self)
        self.register = unsafeBitCast(register, to: Register.self)
        self.unregister = unsafeBitCast(unregister, to: Unregister.self)
    }

    func brightness(of display: CGDirectDisplayID) -> Double? {
        var value: Float = 0
        guard canChange(display), get(display, &value) == 0, value.isFinite else { return nil }
        return Double(min(max(value, 0), 1))
    }

    func setBrightness(_ value: Double, of display: CGDirectDisplayID) {
        _ = set(display, Float(value))
    }

    /// `callback` runs on an arbitrary thread.
    func observe(_ display: CGDirectDisplayID, callback: Callback) -> Bool {
        register(display, UnsafeMutableRawPointer(bitPattern: UInt(display)), callback) == 0
    }

    func stopObserving(_ display: CGDirectDisplayID) {
        _ = unregister(display, UnsafeMutableRawPointer(bitPattern: UInt(display)))
    }
}

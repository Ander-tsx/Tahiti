import Darwin

/// macOS has no public call to lock the screen. This is the one behind the Apple menu command, looked up at
/// run time so that the action is simply unavailable if a future version removes it.
enum ScreenLock {
    private typealias Function = @convention(c) () -> Int32

    static var isAvailable: Bool { function != nil }

    static func lock() -> Bool {
        function?() == 0
    }

    private static let function: Function? = {
        let path = "/System/Library/PrivateFrameworks/login.framework/Versions/Current/login"
        guard let library = dlopen(path, RTLD_LAZY), let symbol = dlsym(library, "SACLockScreenImmediate") else {
            return nil
        }
        return unsafeBitCast(symbol, to: Function.self)
    }()
}

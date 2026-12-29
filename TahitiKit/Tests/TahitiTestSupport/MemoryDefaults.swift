import Foundation

/// Keeps test preferences out of the user's Library folder.
public final class MemoryDefaults: UserDefaults {
    private var values: [String: Any] = [:]

    override public func data(forKey key: String) -> Data? {
        values[key] as? Data
    }

    override public func set(_ value: Any?, forKey key: String) {
        values[key] = value
    }
}

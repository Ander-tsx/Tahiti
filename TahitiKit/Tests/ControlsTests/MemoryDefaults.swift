import Foundation

/// Keeps test preferences out of the user's Library folder.
final class MemoryDefaults: UserDefaults {
    private var values: [String: Any] = [:]

    override func data(forKey key: String) -> Data? {
        values[key] as? Data
    }

    override func set(_ value: Any?, forKey key: String) {
        values[key] = value
    }
}

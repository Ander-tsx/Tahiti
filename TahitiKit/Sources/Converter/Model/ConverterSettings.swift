struct ConverterSettings: Codable, Equatable, Sendable {
    /// Whether dragging files onto the closed island opens the converter.
    var opensForFiles = true
    var quality = Quality.balanced
    /// The last format chosen for each kind of file.
    var formats: [String: String] = [:]
}

import TahitiUI

struct TeleprompterSettings: Codable, Equatable, Sendable {
    static let speeds = 60 ... 260
    static let speedStep = 10
    static let fontSizes = 18.0 ... 48.0
    static let fontStep = 2.0

    /// Words per minute. People usually speak at 120 to 160.
    var speed = 130
    var fontSize = 28.0
    var countsDown = true
    /// For glass that reflects the screen in front of a camera.
    var isMirrored = false
    var shortcut: KeyCombo?
}

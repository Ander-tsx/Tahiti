struct FocusSettings: Codable, Equatable, Sendable {
    var focusMinutes = 25
    var shortBreakMinutes = 5
    var longBreakMinutes = 15
    var sessionsBeforeLongBreak = 4
    var startsBreaksAutomatically = true
    var startsFocusAutomatically = false
    var sound: FocusSound? = .glass
    var sendsNotifications = false

    func minutes(for phase: FocusPhase) -> Int {
        switch phase {
        case .focus: focusMinutes
        case .shortBreak: shortBreakMinutes
        case .longBreak: longBreakMinutes
        }
    }

    func startsAutomatically(_ phase: FocusPhase) -> Bool {
        phase == .focus ? startsFocusAutomatically : startsBreaksAutomatically
    }
}

/// Alert sounds shipped with macOS. Raw values are the names `NSSound` expects.
enum FocusSound: String, Codable, CaseIterable, Sendable {
    case basso = "Basso", blow = "Blow", bottle = "Bottle", frog = "Frog", funk = "Funk", glass = "Glass"
    case hero = "Hero", morse = "Morse", ping = "Ping", pop = "Pop", purr = "Purr", sosumi = "Sosumi"
    case submarine = "Submarine", tink = "Tink"
}

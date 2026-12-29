import Foundation
import TahitiUI

struct AwakeSettings: Codable, Equatable {
    /// Used by the main button, the shortcut and automatic starts. Nil means until stopped.
    var defaultDuration: TimeInterval?
    var keepsDisplayOn = false
    var startsAtLaunch = false
    var startsOnPowerAdapter = false
    var endsOnLowBattery = true
    var batteryThreshold = 10
    var allowsClosedLid = false
    var showsNotices = true
    var shortcut: KeyCombo?
}

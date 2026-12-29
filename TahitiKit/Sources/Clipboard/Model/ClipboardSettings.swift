import Carbon.HIToolbox
import Foundation
import TahitiUI

struct ClipboardSettings: Codable, Equatable {
    enum Retention: Int, Codable, CaseIterable, Identifiable {
        case day = 1, week = 7, month = 30, forever = 0

        var id: Self { self }

        var interval: TimeInterval? {
            self == .forever ? nil : TimeInterval(rawValue) * 86400
        }
    }

    static let itemOptions = [25, 50, 100, 200, 500]
    static let megabyteOptions = [50, 100, 250, 500, 1000]

    var isPaused = false
    var maximumItems = 100
    var maximumMegabytes = 250
    var retention = Retention.month
    var keepsHistoryOnDisk = true
    var clearsOnQuit = false
    var includesOtherDevices = false
    var pastesDirectly = false
    var ignoredBundleIDs = ["com.apple.keychainaccess", "com.apple.Passwords"]
    var shortcut: KeyCombo? = KeyCombo(keyCode: UInt32(kVK_ANSI_V), modifiers: UInt32(controlKey | optionKey))

    var limits: ClipboardLimits {
        ClipboardLimits(
            maximumItems: maximumItems,
            maximumAge: retention.interval,
            maximumBytes: maximumMegabytes * 1_000_000
        )
    }
}

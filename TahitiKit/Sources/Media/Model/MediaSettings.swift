import Foundation

struct MediaSettings: Codable, Equatable {
    var showsLiveActivity = true
    var announcesTrackChanges = false
    /// Off by default because it is the only feature that connects to the internet.
    var showsLyrics = false
    var showsLyricsWhenClosed = true
    var ignoredAppIDs: [String] = []
}

extension MediaSettings {
    /// Settings saved by an older version lack the newer keys.
    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.init()
        func load<Value: Decodable>(_ value: inout Value, _ key: CodingKeys) throws {
            value = try container.decodeIfPresent(Value.self, forKey: key) ?? value
        }
        try load(&showsLiveActivity, .showsLiveActivity)
        try load(&announcesTrackChanges, .announcesTrackChanges)
        try load(&showsLyrics, .showsLyrics)
        try load(&showsLyricsWhenClosed, .showsLyricsWhenClosed)
        try load(&ignoredAppIDs, .ignoredAppIDs)
    }
}

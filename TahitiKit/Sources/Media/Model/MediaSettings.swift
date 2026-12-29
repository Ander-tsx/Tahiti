struct MediaSettings: Codable, Equatable {
    var showsLiveActivity = true
    var announcesTrackChanges = false
    var ignoredAppIDs: [String] = []
}

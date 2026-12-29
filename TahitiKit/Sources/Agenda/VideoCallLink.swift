import Foundation

/// Finds a link to a known video-call service. Hosts are matched exactly so look-alike domains are never offered.
enum VideoCallLink {
    static func find(in candidates: [String?]) -> URL? {
        candidates.lazy.compactMap(\.self).compactMap(firstLink).first
    }

    static func isVideoCall(_ url: URL) -> Bool {
        guard url.scheme?.lowercased() == "https", url.user == nil, url.port == nil,
              let host = url.host(percentEncoded: false)?.lowercased()
        else { return false }
        let path = url.path(percentEncoded: false).lowercased()
        func hasPath(_ prefixes: String...) -> Bool {
            prefixes.contains { path.hasPrefix($0) && path.count > $0.count }
        }
        if host.belongs(to: "zoom.us") || host.belongs(to: "zoomgov.com") {
            return hasPath("/j/", "/my/", "/s/", "/w/", "/wc/")
        }
        switch host {
        case "meet.google.com": return hasPath("/")
        case "teams.microsoft.com": return hasPath("/l/meetup-join/", "/meet/")
        case "teams.live.com": return hasPath("/meet/")
        default: return host.hasSuffix(".webex.com") && host != "www.webex.com" && hasPath("/")
        }
    }

    private static func firstLink(in text: String) -> URL? {
        guard let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue)
        else { return nil }
        let range = NSRange(text.startIndex..., in: text)
        return detector.matches(in: text, range: range).lazy.compactMap(\.url).first(where: isVideoCall)
    }
}

private extension String {
    func belongs(to domain: String) -> Bool {
        self == domain || hasSuffix("." + domain)
    }
}

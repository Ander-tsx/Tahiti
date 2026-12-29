@testable import Agenda
import XCTest

final class VideoCallLinkTests: XCTestCase {
    func testAcceptsKnownServices() throws {
        let links = [
            "https://zoom.us/j/123456789?pwd=abc",
            "https://us02web.zoom.us/j/123456789",
            "https://company.zoom.us/my/ander",
            "https://meet.google.com/abc-defg-hij",
            "https://teams.microsoft.com/l/meetup-join/19%3ameeting_x%40thread.v2/0?context=%7b%7d",
            "https://teams.microsoft.com/meet/123456?p=abc",
            "https://teams.live.com/meet/9876",
            "https://acme.webex.com/meet/jane",
        ]
        for link in links {
            XCTAssertTrue(try VideoCallLink.isVideoCall(XCTUnwrap(URL(string: link))), link)
        }
    }

    func testRejectsLookalikesAndOtherPages() throws {
        let links = [
            "http://zoom.us/j/123",
            "https://notzoom.us/j/123",
            "https://zoom.us.evil.com/j/123",
            "https://zoom.us@evil.com/j/123",
            "https://user@zoom.us/j/123",
            "https://zoom.us:8443/j/123",
            "https://zoom.us/download",
            "https://zoom.us/j/",
            "https://evil.com/?u=https://meet.google.com/abc",
            "https://meet.google.com.evil.com/abc",
            "https://sub.meet.google.com/abc",
            "https://meet.google.com/",
            "https://teams.microsoft.com/",
            "https://evilwebex.com/meet/jane",
            "https://www.webex.com/pricing",
        ]
        for link in links {
            XCTAssertFalse(try VideoCallLink.isVideoCall(XCTUnwrap(URL(string: link))), link)
        }
    }

    func testFindsTheFirstCallInsideText() {
        let notes = """
        Agenda: https://example.com/doc
        <a href="https://meet.google.com/abc-defg-hij">Join</a>, or https://zoom.us/j/1.
        """
        XCTAssertEqual(
            VideoCallLink.find(in: [nil, "Room 4", notes])?.absoluteString, "https://meet.google.com/abc-defg-hij"
        )
        XCTAssertNil(VideoCallLink.find(in: ["https://example.com", nil]))
    }
}

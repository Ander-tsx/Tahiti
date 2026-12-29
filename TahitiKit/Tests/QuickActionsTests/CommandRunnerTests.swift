@testable import QuickActions
import XCTest

/// These run harmless commands that only print, sleep or exit.
final class CommandRunnerTests: XCTestCase {
    func testCapturesOutputAndStatus() async throws {
        let success = try await shell("echo one; echo ' two '; echo")
        XCTAssertEqual(success.ending, .exited(0))
        XCTAssertEqual(success.lastLine, "two")
        let failure = try await shell("echo broken >&2; exit 3")
        XCTAssertEqual(failure.ending, .exited(3))
        XCTAssertEqual(failure.lastLine, "broken")
    }

    func testReadsNothingFromInput() async throws {
        let result = try await shell("cat; echo done")
        XCTAssertEqual(result.lastLine, "done")
    }

    func testKeepsTheEndOfLargeOutput() async throws {
        let result = try await shell("for i in {1..60000}; do echo \"line number $i\"; done")
        XCTAssertEqual(result.lastLine, "line number 60000")
        XCTAssertLessThanOrEqual(result.output.utf8.count, 262_144)
    }

    func testTimeoutStopsChildrenAndEndlessOutput() async throws {
        let start = Date()
        let result = try await shell("yes & sleep 30; echo never", timeout: 0.3)
        XCTAssertEqual(result.ending, .timedOut(0.3))
        XCTAssertLessThan(Date().timeIntervalSince(start), 5)
    }

    func testChildrenAreStoppedToo() async throws {
        let marker = "3\(Int.random(in: 100_000 ... 999_999))"
        _ = try await shell("sleep \(marker) & sleep \(marker); echo", timeout: 0.3)
        let search = try await shell("sleep 0.2; pgrep -f '^sleep \(marker)' || echo none")
        XCTAssertEqual(search.lastLine, "none")
    }

    func testBackgroundChildDoesNotBlockCompletion() async throws {
        let start = Date()
        let result = try await shell("sleep 3 & echo started")
        XCTAssertEqual(result.lastLine, "started")
        XCTAssertLessThan(Date().timeIntervalSince(start), 2)
    }

    func testCancellation() async throws {
        let task = Task { try await shell("sleep 30") }
        try await Task.sleep(for: .milliseconds(200))
        task.cancel()
        do {
            _ = try await task.value
            XCTFail("Expected cancellation")
        } catch {
            XCTAssertTrue(error is CancellationError)
        }
    }

    func testMissingExecutableThrows() async {
        do {
            _ = try await CommandRunner.run(Command(executable: "/nonexistent", arguments: [], timeout: 1))
            XCTFail("Expected an error")
        } catch {}
    }
}

private func shell(_ script: String, timeout: TimeInterval = 10) async throws -> CommandResult {
    try await CommandRunner.run(Command(executable: "/bin/zsh", arguments: ["-c", script], timeout: timeout))
}

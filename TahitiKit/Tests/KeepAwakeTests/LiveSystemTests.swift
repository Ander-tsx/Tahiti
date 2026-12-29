@testable import KeepAwake
import XCTest

/// Exercises the real adapters. None of them needs a permission or changes a setting.
@MainActor
final class LiveSystemTests: XCTestCase {
    func testAssertionsAppearInPowerManagementAndAreReleased() throws {
        let assertions = PowerAssertions()
        XCTAssertTrue(assertions.hold(keepsDisplayOn: true))
        XCTAssertEqual(try ownAssertions(), ["PreventUserIdleDisplaySleep", "PreventUserIdleSystemSleep"])
        XCTAssertTrue(assertions.hold(keepsDisplayOn: false))
        XCTAssertEqual(try ownAssertions(), ["PreventUserIdleSystemSleep"])
        assertions.release()
        XCTAssertEqual(try ownAssertions(), [])
    }

    func testWallClockFiresAndCancels() async throws {
        let clock = WallClock()
        let fired = expectation(description: "fired")
        clock.schedule(at: Date() + 0.05) { fired.fulfill() }
        await fulfillment(of: [fired], timeout: 2)

        clock.schedule(at: Date() + 0.05) { XCTFail("Cancelled timers must not fire") }
        clock.cancel()
        try await Task.sleep(for: .seconds(0.2))
    }

    func testReadsSleepSetting() async {
        let runner = SleepSettingRunner()
        let value = await withCheckedContinuation { continuation in
            runner.readSleepDisabled { continuation.resume(returning: $0) }
        }
        XCTAssertNotNil(value)
    }

    private func ownAssertions() throws -> Set<String> {
        let process = Process()
        let pipe = Pipe()
        process.executableURL = URL(filePath: "/usr/bin/pmset")
        process.arguments = ["-g", "assertions"]
        process.standardOutput = pipe
        try process.run()
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        let lines = (String(bytes: data, encoding: .utf8) ?? "").split(separator: "\n")
            .filter { $0.contains("pid \(ProcessInfo.processInfo.processIdentifier)(") && $0.contains("Tahiti is") }
        let kinds = ["PreventUserIdleDisplaySleep", "PreventUserIdleSystemSleep"]
        return Set(kinds.filter { kind in lines.contains { $0.contains(kind) } })
    }
}

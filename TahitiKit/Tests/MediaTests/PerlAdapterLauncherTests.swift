@testable import Media
import XCTest

final class PerlAdapterLauncherTests: XCTestCase {
    private var directory = URL.temporaryDirectory

    override func setUpWithError() throws {
        directory = URL.temporaryDirectory.appending(path: "TahitiMedia-\(UUID().uuidString)")
        let resources = directory.appending(path: "MediaRemoteAdapter.framework/Resources")
        try FileManager.default.createDirectory(at: resources, withIntermediateDirectories: true)
        let script = #"$SIG{TERM} = "IGNORE"; $| = 1; print "$$ $ARGV[1]\n"; <STDIN>;"#
        try Data(script.utf8).write(to: resources.appending(path: "mediaremote-adapter.pl"))
    }

    override func tearDownWithError() throws {
        try FileManager.default.removeItem(at: directory)
    }

    func testMissingAdapterIsReported() {
        XCTAssertNil(PerlAdapterLauncher(frameworksDirectory: nil))
        XCTAssertNil(PerlAdapterLauncher(frameworksDirectory: directory.appending(path: "nowhere")))
    }

    /// The script ignores SIGTERM, so this also proves that closing its input is enough.
    func testTerminateEndsTheProcess() async throws {
        let launcher = try XCTUnwrap(PerlAdapterLauncher(frameworksDirectory: directory))
        let session = try launcher.launch(["stream"])
        var received = Data()
        for await chunk in session.output {
            received.append(chunk)
            session.terminate()
        }
        let parts = try XCTUnwrap(String(bytes: received, encoding: .utf8)).split(whereSeparator: \.isWhitespace)
        XCTAssertEqual(parts.last, "stream")
        let pid = try XCTUnwrap(parts.first.flatMap { pid_t($0) })
        for _ in 0 ..< 200 where kill(pid, 0) == 0 {
            try await Task.sleep(for: .milliseconds(5))
        }
        XCTAssertEqual(kill(pid, 0), -1)
    }
}

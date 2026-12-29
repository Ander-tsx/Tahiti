import Foundation

/// A running adapter process. `output` ends when the process does.
struct AdapterSession: Sendable {
    let output: AsyncStream<Data>
    /// Safe to call more than once and from any thread.
    let terminate: @Sendable () -> Void
}

protocol AdapterLaunching: Sendable {
    func launch(_ arguments: [String]) throws -> AdapterSession
}

/// Runs the bundled adapter with `/usr/bin/perl`, which macOS allows to read now playing information.
struct PerlAdapterLauncher: AdapterLaunching {
    private static let killDelay: TimeInterval = 1

    private let framework: URL
    private let script: URL

    /// Fails when the adapter is not embedded, as in package tests and previews.
    init?(frameworksDirectory: URL?) {
        guard let framework = frameworksDirectory?.appending(path: "MediaRemoteAdapter.framework") else { return nil }
        let script = framework.appending(path: "Resources/mediaremote-adapter.pl")
        guard FileManager.default.isReadableFile(atPath: script.path) else { return nil }
        self.framework = framework
        self.script = script
    }

    func launch(_ arguments: [String]) throws -> AdapterSession {
        let process = Process()
        let input = Pipe()
        let output = Pipe()
        process.executableURL = URL(filePath: "/usr/bin/perl")
        process.arguments = [script.path, framework.path] + arguments
        process.environment = Self.environment
        process.standardInput = input
        process.standardOutput = output
        process.standardError = FileHandle.nullDevice
        try process.run()

        let writer = input.fileHandleForWriting
        return AdapterSession(output: Self.chunks(from: output.fileHandleForReading)) {
            try? writer.close()
            guard process.isRunning else { return }
            process.terminate()
            DispatchQueue.global(qos: .utility).asyncAfter(deadline: .now() + Self.killDelay) {
                if process.isRunning { kill(process.processIdentifier, SIGKILL) }
            }
        }
    }

    /// Leaves out inherited variables such as PERL5LIB and DYLD_* that could change what the script loads.
    private static var environment: [String: String] {
        ProcessInfo.processInfo.environment
            .filter { ["HOME", "USER", "TMPDIR", "LANG"].contains($0.key) }
            .merging(["TAHITI_EXIT_ON_STDIN_EOF": "1"]) { $1 }
    }

    private static func chunks(from handle: FileHandle) -> AsyncStream<Data> {
        AsyncStream { continuation in
            handle.readabilityHandler = { handle in
                let data = handle.availableData
                if data.isEmpty {
                    handle.readabilityHandler = nil
                    continuation.finish()
                } else {
                    continuation.yield(data)
                }
            }
            continuation.onTermination = { _ in handle.readabilityHandler = nil }
        }
    }
}

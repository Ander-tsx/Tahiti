import Foundation

/// Runs a command line tool, quietly. Cancelling the task stops it.
enum ToolRunner {
    struct Output: Sendable {
        let status: Int32
        let text: String
        let errors: String
    }

    static func run(
        _ tool: URL, _ arguments: [String], onLine: @escaping @Sendable (String) -> Void = { _ in }
    ) async throws -> Output {
        let process = Process()
        process.executableURL = tool
        process.arguments = arguments
        process.standardInput = FileHandle.nullDevice
        let output = Pipe()
        let errors = Pipe()
        process.standardOutput = output
        process.standardError = errors
        let running = RunningTool(process)
        return try await withTaskCancellationHandler {
            try Task.checkCancellation()
            let exit = AsyncStream<Void> { continuation in
                process.terminationHandler = { _ in continuation.finish() }
            }
            try running.start()
            async let text = read(output, onLine: onLine)
            async let message = read(errors)
            let (printed, reported) = await (text, message)
            for await _ in exit {}
            try Task.checkCancellation()
            return Output(status: process.terminationStatus, text: printed, errors: reported)
        } onCancel: {
            running.stop()
        }
    }

    /// Like `run`, but any failure throws with the last thing the tool said.
    static func check(
        _ tool: URL, _ arguments: [String], onLine: @escaping @Sendable (String) -> Void = { _ in }
    ) async throws {
        let output = try await run(tool, arguments, onLine: onLine)
        guard output.status != 0 else { return }
        let lines = (output.errors + output.text).split(whereSeparator: \.isNewline)
        let message = lines.last.map { String($0.prefix(160)) }
        throw message.map(ConversionError.tool) ?? .unreadable
    }

    private static func read(_ pipe: Pipe, onLine: @escaping @Sendable (String) -> Void = { _ in }) async -> String {
        var text = ""
        do {
            for try await line in pipe.fileHandleForReading.bytes.lines {
                onLine(line)
                text += line + "\n"
            }
        } catch {}
        return text
    }
}

/// `Process` may be terminated from any thread; the lock keeps a stop from racing the launch.
private final class RunningTool: @unchecked Sendable {
    private let process: Process
    private let lock = NSLock()
    private var isStopped = false

    init(_ process: Process) {
        self.process = process
    }

    func start() throws {
        try lock.withLock {
            guard !isStopped else { throw CancellationError() }
            try process.run()
        }
    }

    func stop() {
        lock.withLock {
            isStopped = true
            if process.isRunning { process.terminate() }
        }
    }
}

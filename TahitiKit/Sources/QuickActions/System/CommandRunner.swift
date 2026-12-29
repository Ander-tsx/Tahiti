import Foundation

struct CommandResult: Equatable, Sendable {
    enum Ending: Equatable, Sendable {
        case exited(Int32)
        case timedOut(TimeInterval)
    }

    let ending: Ending
    /// The end of the combined output.
    let output: String

    var lastLine: String? {
        output.split(whereSeparator: \.isNewline)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .last { !$0.isEmpty }
            .map { String($0.prefix(120)) }
    }
}

enum CommandRunner {
    /// Cancelling the calling task stops the command.
    static func run(_ command: Command) async throws -> CommandResult {
        let running = RunningCommand(command)
        return try await withTaskCancellationHandler {
            try Task.checkCancellation()
            return try await withCheckedThrowingContinuation { running.start($0) }
        } onCancel: {
            running.stop(.cancelled)
        }
    }
}

/// All state is confined to `queue`.
private final class RunningCommand: @unchecked Sendable {
    enum StopReason {
        case timedOut, cancelled
    }

    private static let outputLimit = 262_144
    /// Capacity of a pipe, so one read empties it.
    private static let readSize = 65536
    private let command: Command
    private let process = Process()
    private let pipe = Pipe()
    private let queue = DispatchQueue(label: "Tahiti.Command")
    private var reader: (any DispatchSourceRead)?
    private var output = Data()
    private var stopReason: StopReason?

    init(_ command: Command) {
        self.command = command
    }

    func start(_ continuation: CheckedContinuation<CommandResult, any Error>) {
        queue.async { [self] in
            guard stopReason == nil else { return continuation.resume(throwing: CancellationError()) }
            process.executableURL = URL(filePath: command.executable)
            process.arguments = command.arguments
            process.currentDirectoryURL = .homeDirectory
            process.standardInput = FileHandle.nullDevice
            process.standardOutput = pipe
            process.standardError = pipe
            process.terminationHandler = { [self] _ in
                queue.async { continuation.resume(with: self.finish()) }
            }
            let descriptor = pipe.fileHandleForReading.fileDescriptor
            _ = fcntl(descriptor, F_SETFL, O_NONBLOCK)
            do {
                try process.run()
            } catch {
                process.terminationHandler = nil
                return continuation.resume(throwing: error)
            }
            startReading(descriptor)
            if let timeout = command.timeout {
                queue.asyncAfter(deadline: .now() + timeout) { [weak self] in self?.stopNow(.timedOut) }
            }
        }
    }

    func stop(_ reason: StopReason) {
        queue.async { self.stopNow(reason) }
    }

    private func stopNow(_ reason: StopReason) {
        guard stopReason == nil else { return }
        stopReason = reason
        guard process.isRunning else { return }
        signal(SIGTERM)
        queue.asyncAfter(deadline: .now() + 2) { [weak self] in
            guard let self, process.isRunning else { return }
            signal(SIGKILL)
        }
    }

    /// Reaches everything the command started when it leads its own process group.
    private func signal(_ number: Int32) {
        let identifier = process.processIdentifier
        kill(getpgid(identifier) == identifier ? -identifier : identifier, number)
    }

    /// Does not wait for end of file, which a background child could hold back forever.
    private func finish() -> Result<CommandResult, any Error> {
        process.terminationHandler = nil
        reader?.cancel()
        readAvailable()
        let text = String(bytes: output, encoding: .utf8) ?? String(bytes: output, encoding: .isoLatin1) ?? ""
        switch stopReason {
        case .cancelled: return .failure(CancellationError())
        case .timedOut: return .success(CommandResult(ending: .timedOut(command.timeout ?? 0), output: text))
        case nil: return .success(CommandResult(ending: .exited(process.terminationStatus), output: text))
        }
    }

    private func startReading(_ descriptor: Int32) {
        let reader = DispatchSource.makeReadSource(fileDescriptor: descriptor, queue: queue)
        reader.setEventHandler { [weak self] in self?.readAvailable() }
        // Keeps the pipe, and so its descriptor, open until the source is done with it.
        reader.setCancelHandler { [self] in self.reader = nil }
        self.reader = reader
        reader.activate()
    }

    private func readAvailable() {
        var buffer = [UInt8](repeating: 0, count: Self.readSize)
        let count = read(pipe.fileHandleForReading.fileDescriptor, &buffer, buffer.count)
        if count == 0 { reader?.cancel() }
        guard count > 0 else { return }
        output.append(contentsOf: buffer[..<count])
        output = Data(output.suffix(Self.outputLimit))
    }
}

import Foundation

/// Streams now playing updates from the adapter process and restarts it when it exits.
@MainActor
final class AdapterMediaSource: MediaSource {
    typealias Sleep = @Sendable (Duration) async throws -> Void

    /// Merges the bursts most players send when the track changes.
    private nonisolated static let streamArguments = ["stream", "--micros", "--debounce=50"]

    private let launcher: any AdapterLaunching
    private let policy: RestartPolicy
    private let sleep: Sleep
    private var supervision: Task<Void, Never>?
    private var delivery: Task<Void, Never>?
    private var commands: AsyncStream<MediaCommand>.Continuation?

    init(
        launcher: any AdapterLaunching,
        policy: RestartPolicy = RestartPolicy(),
        sleep: @escaping Sleep = { try await Task.sleep(for: $0) }
    ) {
        self.launcher = launcher
        self.policy = policy
        self.sleep = sleep
    }

    func start(onEvent: @escaping @MainActor (MediaSourceEvent) -> Void) {
        stop()
        supervision = Task { [launcher, policy, sleep] in
            await Self.supervise(launcher, policy: policy, sleep: sleep) { event in
                await MainActor.run {
                    if !Task.isCancelled { onEvent(event) }
                }
            }
        }
        let (queue, commands) = AsyncStream.makeStream(of: MediaCommand.self)
        self.commands = commands
        delivery = Task { [launcher] in
            await Self.deliver(queue, with: launcher)
        }
    }

    func stop() {
        supervision?.cancel()
        supervision = nil
        delivery?.cancel()
        delivery = nil
        commands?.finish()
        commands = nil
    }

    func perform(_ command: MediaCommand) {
        commands?.yield(command)
    }

    private nonisolated static func supervise(
        _ launcher: any AdapterLaunching,
        policy: RestartPolicy,
        sleep: Sleep,
        emit: @Sendable (MediaSourceEvent) async -> Void
    ) async {
        var policy = policy
        while !Task.isCancelled {
            let start = ContinuousClock.now
            if let session = try? launcher.launch(streamArguments) {
                await read(session, emit: emit)
            }
            guard !Task.isCancelled else { return }
            guard let delay = policy.delay(afterRunningFor: start.duration(to: .now)) else {
                return await emit(.unavailable)
            }
            await emit(.nothingPlaying)
            try? await sleep(delay)
        }
    }

    private nonisolated static func read(
        _ session: AdapterSession,
        emit: @Sendable (MediaSourceEvent) async -> Void
    ) async {
        await withTaskCancellationHandler {
            var lines = LineBuffer()
            var reducer = PayloadReducer()
            for await chunk in session.output {
                for line in lines.append(chunk) {
                    guard let event = reducer.apply(line, now: .now) else { continue }
                    await emit(event)
                }
            }
        } onCancel: {
            session.terminate()
        }
        session.terminate()
    }

    /// Commands run one after another so that quick clicks keep their order.
    private nonisolated static func deliver(
        _ queue: AsyncStream<MediaCommand>,
        with launcher: any AdapterLaunching
    ) async {
        for await command in queue {
            guard let session = try? launcher.launch(command.adapterArguments) else { continue }
            await withTaskCancellationHandler {
                for await _ in session.output {}
            } onCancel: {
                session.terminate()
            }
            session.terminate()
        }
    }
}

extension MediaCommand {
    var adapterArguments: [String] {
        switch self {
        case .togglePlayPause: ["send", String(RemoteCommand.togglePlayPause)]
        case .next: ["send", String(RemoteCommand.next)]
        case .previous: ["send", String(RemoteCommand.previous)]
        case let .seek(position): ["seek", String(Int(max(0, position) * 1_000_000))]
        }
    }
}

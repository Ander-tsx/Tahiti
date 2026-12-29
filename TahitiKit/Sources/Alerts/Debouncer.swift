/// Runs only the last action once changes stop. Time asleep does not count, so waking up does not cut a delay short.
@MainActor
final class Debouncer {
    private var task: Task<Void, Never>?

    func schedule(after delay: Duration, action: @escaping @MainActor () -> Void) {
        task?.cancel()
        task = Task {
            try? await Task.sleep(for: delay, clock: .suspending)
            guard !Task.isCancelled else { return }
            action()
        }
    }

    func cancel() {
        task?.cancel()
        task = nil
    }
}

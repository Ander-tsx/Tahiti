import Observation

/// Calls `apply` with the current value and again whenever the observable state read by `value` changes.
@MainActor
final class ObservationLoop<Value: Equatable> {
    private let value: () -> Value
    private let apply: (Value) -> Void
    private var last: Value?
    private var isCancelled = false

    init(_ value: @escaping () -> Value, apply: @escaping (Value) -> Void) {
        self.value = value
        self.apply = apply
        update()
    }

    func cancel() {
        isCancelled = true
    }

    private func update() {
        guard !isCancelled else { return }
        let current = withObservationTracking(value) { [weak self] in
            Task { @MainActor in self?.update() }
        }
        guard current != last else { return }
        last = current
        apply(current)
    }
}

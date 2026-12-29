import Observation
import TahitiCore

/// Tracks the system-wide setting that stops the Mac from sleeping when its lid closes.
///
/// Changing it either way needs an administrator, so it can outlive a session or the app. A stored marker records
/// that Tahiti turned it on, which lets the next launch notice and offer to undo it.
@MainActor
@Observable
final class ClosedLidController {
    enum Event: Equatable {
        case enabled, restored, enableCancelled, stillDisabled, alreadyDisabled
        case failed(String)
    }

    static let markerKey = "keep-awake.closed-lid-marker"

    private(set) var isSleepDisabled = false
    private(set) var isOwned = false
    private(set) var isPending = false

    @ObservationIgnored var onEvent: (Event) -> Void = { _ in }
    @ObservationIgnored private let preferences: PreferencesStore
    @ObservationIgnored private let runner: any SleepSettingRunning
    /// Tells the current request to turn the setting on from ones that were withdrawn.
    @ObservationIgnored private var attempt = 0

    init(preferences: PreferencesStore, runner: any SleepSettingRunning) {
        self.preferences = preferences
        self.runner = runner
    }

    var isEngaged: Bool { isSleepDisabled && isOwned }

    func activate() {
        isOwned = preferences.load(Bool.self, for: Self.markerKey) ?? false
        refresh { [weak self] in
            guard let self, isEngaged, !isPending else { return }
            onEvent(.stillDisabled)
        }
    }

    func refresh(then completion: @escaping @MainActor () -> Void = {}) {
        runner.readSleepDisabled { [weak self] value in
            guard let self else { return }
            if let value {
                isSleepDisabled = value
                if !value, !isPending { setOwned(false) }
            }
            completion()
        }
    }

    func enable() {
        guard !isPending else { return }
        isPending = true
        attempt += 1
        runner.readSleepDisabled { [weak self, attempt] value in
            guard let self, isPending, attempt == self.attempt else { return }
            if value == false {
                isSleepDisabled = false
                return requestEnable()
            }
            // An unreadable setting may belong to someone else, so it is never claimed.
            isPending = false
            isSleepDisabled = value ?? isSleepDisabled
            onEvent(value == nil ? .failed("") : .alreadyDisabled)
        }
    }

    /// Undoes the setting when Tahiti made it, including a request still waiting for approval.
    func restore() {
        if isPending, !isSleepDisabled {
            isPending = false
            attempt += 1
            runner.cancel()
        } else if isEngaged {
            allowSleep()
        }
    }

    /// Undoes the setting even when another app or command made it. The prompt runs in its own process, so it
    /// stays available while Tahiti quits.
    func allowSleep() {
        guard isSleepDisabled, !isPending else { return }
        isPending = true
        runner.setSleepDisabled(false) { [weak self] outcome in
            self?.finishRestore(outcome)
        }
    }

    private func requestEnable() {
        setOwned(true)
        runner.setSleepDisabled(true) { [weak self, attempt] outcome in
            self?.finishEnable(outcome, isWithdrawn: attempt != self?.attempt)
        }
    }

    private func finishEnable(_ outcome: SleepSettingOutcome, isWithdrawn: Bool) {
        if !isWithdrawn {
            isPending = false
            // The user declined, so if sleep is disabled by now, someone else did it.
            if outcome == .cancelled { setOwned(false) }
        }
        if outcome == .done { isSleepDisabled = true }
        refresh { [weak self] in
            guard let self, !isPending else { return }
            switch outcome {
            case _ where isEngaged: onEvent(.enabled)
            case .done: onEvent(.failed(""))
            case .cancelled: onEvent(.enableCancelled)
            case let .failed(message): onEvent(.failed(message))
            }
        }
    }

    private func finishRestore(_ outcome: SleepSettingOutcome) {
        isPending = false
        if outcome == .done { isSleepDisabled = false }
        refresh { [weak self] in
            guard let self else { return }
            if isSleepDisabled {
                onEvent(.stillDisabled)
            } else {
                setOwned(false)
                onEvent(.restored)
            }
        }
    }

    private func setOwned(_ value: Bool) {
        guard isOwned != value else { return }
        isOwned = value
        preferences.save(value, for: Self.markerKey)
    }
}

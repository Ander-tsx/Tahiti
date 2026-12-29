import Foundation

enum SleepSettingOutcome: Equatable {
    case done, cancelled
    case failed(String)
}

@MainActor
protocol SleepSettingRunning: AnyObject {
    /// Passes nil when the setting cannot be read.
    func readSleepDisabled(completion: @escaping @MainActor (Bool?) -> Void)
    /// Starts the request before returning and shows the macOS administrator prompt.
    func setSleepDisabled(_ isDisabled: Bool, completion: @escaping @MainActor (SleepSettingOutcome) -> Void)
    func cancel()
}

final class SleepSettingRunner: SleepSettingRunning {
    nonisolated static let cancelledStatus: Int32 = -128
    private var request: Process?

    func readSleepDisabled(completion: @escaping @MainActor (Bool?) -> Void) {
        launch("/usr/bin/pmset", ["-g"]) { status, output, _ in
            completion(status == 0 ? Self.parseSleepDisabled(output) : nil)
        }
    }

    func setSleepDisabled(_ isDisabled: Bool, completion: @escaping @MainActor (SleepSettingOutcome) -> Void) {
        request = launch("/usr/bin/osascript", Self.arguments(isDisabled: isDisabled)) { [weak self] status, _, error in
            if self?.request?.isRunning == false { self?.request = nil }
            completion(Self.outcome(status: status, error: error))
        }
    }

    func cancel() {
        request?.terminate()
        request = nil
    }

    nonisolated static func parseSleepDisabled(_ output: String) -> Bool? {
        guard !output.isEmpty else { return nil }
        return output.split(separator: "\n").contains { line in
            line.split(whereSeparator: \.isWhitespace) == ["SleepDisabled", "1"]
        }
    }

    nonisolated static func outcome(status: Int32, error: String) -> SleepSettingOutcome {
        if status == 0 { return .done }
        return status == cancelledStatus || error
            .contains("(-128)") ? .cancelled : .failed(error.trimmingCharacters(in: .whitespacesAndNewlines))
    }

    /// The command is fixed. Only the prompt text is an argument, so nothing is interpolated into the script.
    nonisolated static func arguments(isDisabled: Bool) -> [String] {
        let command = isDisabled ? "/usr/bin/pmset -a disablesleep 1" : "/usr/bin/pmset -a disablesleep 0"
        let prompt = isDisabled
            ? String(localized: "Tahiti wants to keep your Mac awake with the lid closed. Keep it ventilated.")
            : String(localized: "Tahiti wants to let your Mac sleep normally again when the lid is closed.")
        return [
            "-e", "on run argv",
            "-e", "do shell script \"\(command)\" with prompt (item 1 of argv) with administrator privileges",
            "-e", "end run",
            prompt,
        ]
    }

    @discardableResult
    private func launch(
        _ path: String,
        _ arguments: [String],
        completion: @escaping @MainActor (Int32, String, String) -> Void
    ) -> Process? {
        let process = Process()
        let output = Pipe()
        let error = Pipe()
        process.executableURL = URL(filePath: path)
        process.arguments = arguments
        process.standardInput = FileHandle.nullDevice
        process.standardOutput = output
        process.standardError = error
        process.terminationHandler = { process in
            let wasTerminated = process.terminationReason == .uncaughtSignal
            let status = wasTerminated ? Self.cancelledStatus : process.terminationStatus
            let outputText = Self.text(from: output)
            let errorText = Self.text(from: error)
            Task { @MainActor in completion(status, outputText, errorText) }
        }
        do {
            try process.run()
            return process
        } catch {
            let message = error.localizedDescription
            Task { @MainActor in completion(-1, "", message) }
            return nil
        }
    }

    private nonisolated static func text(from pipe: Pipe) -> String {
        String(bytes: pipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
    }
}

import AppKit
import Observation
import TahitiUI

@MainActor
@Observable
final class ConverterController {
    enum Phase: Equatable {
        case choosing
        case converting(Double)
        case finished([URL])
    }

    typealias Convert = @Sendable (ConversionJob) async throws -> [URL]

    static let moduleID = "converter"
    private static let settingsKey = "converter.settings"
    private static let dragPin = "converter.drag"

    private(set) var files: [URL] = []
    private(set) var phase = Phase.choosing
    /// What went wrong with the last files or the last conversion.
    private(set) var message: String?
    private(set) var ffmpeg: FFmpeg?
    var format: FileFormat? {
        didSet {
            guard let format, format != oldValue, let kind = files.first.flatMap(FileKind.init) else { return }
            settings.formats[kind.rawValue] = format.rawValue
        }
    }

    var settings: ConverterSettings {
        didSet { if settings != oldValue { context.preferences.save(settings, for: Self.settingsKey) } }
    }

    @ObservationIgnored private let context: ModuleContext
    @ObservationIgnored private let workspace: URL
    @ObservationIgnored private let convert: Convert
    @ObservationIgnored private var work: Task<Void, Never>?
    /// Where the current results are.
    @ObservationIgnored private var folder: URL?
    /// Whether another app may still need the results, because they were copied or dragged.
    @ObservationIgnored private var areResultsShared = false

    init(
        context: ModuleContext,
        workspace: URL = FileManager.default.temporaryDirectory.appending(path: "Tahiti Converter"),
        convert: @escaping Convert = { try await $0.run() }
    ) {
        self.context = context
        self.workspace = workspace
        self.convert = convert
        settings = context.preferences.load(for: Self.settingsKey) ?? ConverterSettings()
    }

    var formats: [FileFormat] { FileFormat.common(to: files, ffmpeg: ffmpeg) }

    var contentHeight: CGFloat {
        switch phase {
        case .converting: return IslandMetrics.messageHeight
        case .finished: return IslandMetrics.promptHeight
        case .choosing:
            guard !files.isEmpty else { return IslandMetrics.promptHeight }
            // Rows, and the margins and buttons around them.
            let list = 36 * CGFloat(files.count) + 52
            let choices = 36 * CGFloat((formats.count + 3) / 4) + (message == nil ? 44 : 84)
            return min(max(150, list, choices), 260)
        }
    }

    /// Opens the converter from Home.
    func show() { context.island.selectedModuleID = Self.moduleID }

    func activate() {
        try? FileManager.default.removeItem(at: workspace)
        Task { await findFFmpeg() }
    }

    /// Results in use by other apps stay until the next launch.
    func deactivate() { clear() }

    func findFFmpeg() async {
        ffmpeg = await FFmpeg.find()
        chooseFormat()
    }

    // MARK: Files

    func receive(_ urls: [URL]) {
        // A result dropped back where it came from is not a new file.
        let results = workspace.standardizedFileURL.path
        guard !urls.contains(where: { $0.standardizedFileURL.path.hasPrefix(results) }) else { return }
        if phase != .choosing { clear() }
        let supported = urls.filter { FileKind($0) != nil && !files.contains($0) }
        let rejected = urls.first { FileKind($0) == nil }
        files += supported
        message = rejected.map { String(localized: "\($0.lastPathComponent) cannot be converted.") }
        chooseFormat()
    }

    func remove(_ file: URL) {
        files.removeAll { $0 == file }
        message = nil
        chooseFormat()
    }

    /// Forgets everything, including results that were not saved.
    func clear() {
        work?.cancel()
        work = nil
        if let folder, !areResultsShared { try? FileManager.default.removeItem(at: folder) }
        folder = nil
        areResultsShared = false
        phase = .choosing
        files = []
        message = nil
        format = nil
    }

    func chooseFiles() {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = true
        panel.allowedContentTypes = FileKind.openable
        present(panel) { [weak self] in self?.receive(panel.urls) }
    }

    private func chooseFormat() {
        let formats = formats
        if let format, formats.contains(format) { return }
        let last = files.first.flatMap(FileKind.init).flatMap { settings.formats[$0.rawValue] }
        format = last.flatMap(FileFormat.init).flatMap { formats.contains($0) ? $0 : nil } ?? formats.first
        guard !files.isEmpty, formats.isEmpty else { return }
        message = files.contains(where: FileKind.needsFFmpeg) && ffmpeg == nil
            ? String(localized: "This format needs ffmpeg. See the Converter settings.")
            : String(localized: "These files have no format in common.")
    }

    // MARK: Conversion

    func start() {
        guard phase == .choosing, let format, !files.isEmpty else { return }
        let folder = workspace.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        } catch {
            message = error.localizedDescription
            return
        }
        self.folder = folder
        message = nil
        phase = .converting(0)
        let jobs = files.map {
            ConversionJob(source: $0, format: format, quality: settings.quality, directory: folder, ffmpeg: ffmpeg)
        }
        work = Task { [weak self, convert] in
            var results: [URL] = []
            var failures: [String] = []
            for (index, var job) in jobs.enumerated() {
                job.report = { part in
                    Task { @MainActor in
                        guard self?.folder == folder else { return }
                        self?.advance(to: (Double(index) + part) / Double(jobs.count))
                    }
                }
                do {
                    results += try await convert(job)
                } catch {
                    failures.append("\(job.source.lastPathComponent): \(error.localizedDescription)")
                }
                if Task.isCancelled { break }
                self?.advance(to: Double(index + 1) / Double(jobs.count))
            }
            if Task.isCancelled || results.isEmpty { try? FileManager.default.removeItem(at: folder) }
            if !Task.isCancelled { self?.finish(results, failures) }
        }
    }

    func cancel() {
        work?.cancel()
        work = nil
        folder = nil
        phase = .choosing
    }

    /// Reports arrive out of order, and may arrive after the end.
    private func advance(to progress: Double) {
        if case let .converting(current) = phase, progress > current { phase = .converting(min(progress, 1)) }
    }

    private func finish(_ results: [URL], _ failures: [String]) {
        work = nil
        message = failures.first
        phase = results.isEmpty ? .choosing : .finished(results)
        guard !context.island.isExpanded else { return }
        context.notices.post(Notice(
            symbolName: results.isEmpty ? "exclamationmark.triangle.fill" : "checkmark.circle.fill",
            title: results.isEmpty ? String(localized: "Conversion failed") : String(localized: "Conversion finished"),
            detail: results.first?.lastPathComponent, tint: results.isEmpty ? .orange : .green
        ))
    }

    // MARK: Results

    func copyResults() {
        guard case let .finished(results) = phase else { return }
        areResultsShared = true
        NSPasteboard.general.clearContents()
        NSPasteboard.general.writeObjects(results.map { $0 as NSURL })
        context.notices.post(Notice(symbolName: "doc.on.doc.fill", title: String(localized: "Copied")))
    }

    func saveResults() {
        guard case let .finished(results) = phase, let first = results.first else { return }
        let home = files.first?.deletingLastPathComponent()
        if results.count == 1 {
            let panel = NSSavePanel()
            panel.nameFieldStringValue = first.lastPathComponent
            panel.directoryURL = home
            present(panel) { [weak self] in self?.save([first]) { _ in panel.url } }
        } else {
            let panel = NSOpenPanel()
            panel.canChooseDirectories = true
            panel.canChooseFiles = false
            panel.canCreateDirectories = true
            panel.directoryURL = home
            panel.prompt = String(localized: "Save Here")
            present(panel) { [weak self] in
                guard let folder = panel.url else { return }
                self?.save(results) { FreeName.url(for: $0, in: folder) }
            }
        }
    }

    func setDragging(_ isDragging: Bool) {
        if isDragging { areResultsShared = true }
        context.island.setPinned(isDragging, by: Self.dragPin)
    }

    private func save(_ results: [URL], to destination: (URL) -> URL?) {
        do {
            for result in results {
                guard let target = destination(result) else { return }
                // The save panel already asked before replacing a file.
                if FileManager.default.fileExists(atPath: target.path) {
                    _ = try FileManager.default.replaceItemAt(target, withItemAt: copy(of: result))
                } else {
                    try FileManager.default.copyItem(at: result, to: target)
                }
            }
            context.notices.post(Notice(
                symbolName: "checkmark.circle.fill",
                title: String(localized: "Saved"),
                tint: .green
            ))
        } catch {
            message = error.localizedDescription
        }
    }

    private func copy(of file: URL) throws -> URL {
        let copy = file.deletingLastPathComponent().appending(path: "\(UUID().uuidString).\(file.pathExtension)")
        try FileManager.default.copyItem(at: file, to: copy)
        return copy
    }

    /// The island floats above every window, so it steps aside while a panel is open.
    private func present(_ panel: NSSavePanel, onChoice: @escaping @MainActor () -> Void) {
        context.island.collapse()
        NSApp.activate(ignoringOtherApps: true)
        panel.begin { [weak self] response in
            if response == .OK { onChoice() }
            self?.context.island.expand(moduleID: Self.moduleID)
        }
    }
}

enum FreeName {
    /// The name of `file` inside `folder`, numbered when it is taken.
    static func url(for file: URL, in folder: URL) -> URL {
        let base = file.deletingPathExtension().lastPathComponent
        let suffix = file.pathExtension.isEmpty ? "" : ".\(file.pathExtension)"
        var candidate = folder.appending(path: base + suffix, directoryHint: .notDirectory)
        var number = 2
        while FileManager.default.fileExists(atPath: candidate.path) {
            candidate = folder.appending(path: "\(base) \(number)\(suffix)", directoryHint: .notDirectory)
            number += 1
        }
        return candidate
    }
}

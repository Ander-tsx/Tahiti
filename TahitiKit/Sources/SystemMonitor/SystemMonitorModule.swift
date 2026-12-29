import Observation
import SwiftUI
import TahitiCore
import TahitiUI

@MainActor
@Observable
public final class SystemMonitorModule: IslandModule {
    static let settingsKey = "system.settings"
    private static let historyLength = 40
    private static let appLimit = 12

    public let descriptor = ModuleDescriptor(
        id: "system",
        title: String(localized: "System"),
        summary: String(localized: "Processor, memory, network and battery, and the apps that use them most."),
        symbolName: "gauge.with.dots.needle.50percent"
    )

    private(set) var reading: SystemReading?
    private(set) var processorHistory: [Double] = []
    private(set) var memoryHistory: [Double] = []
    var settings: SystemMonitorSettings {
        didSet {
            guard settings != oldValue else { return }
            context.preferences.save(settings, for: Self.settingsKey)
            updateSampling()
        }
    }

    @ObservationIgnored private let context: ModuleContext
    @ObservationIgnored private let sampler: any SystemSampling
    @ObservationIgnored private let interval: (open: Duration, closed: Duration)
    @ObservationIgnored private var isActive = false
    /// Views on screen, and whether each one lists the apps.
    @ObservationIgnored private var visibleViews: [UUID: Bool] = [:]
    @ObservationIgnored private var sampling: Task<Void, Never>?

    public convenience init(context: ModuleContext) {
        self.init(context: context, sampler: SystemSampler(), interval: (.seconds(2), .seconds(5)))
    }

    init(context: ModuleContext, sampler: any SystemSampling, interval: (open: Duration, closed: Duration)) {
        self.context = context
        self.sampler = sampler
        self.interval = interval
        settings = context.preferences.load(for: Self.settingsKey) ?? SystemMonitorSettings()
    }

    public var liveActivity: LiveActivity? {
        guard settings.showsWhenClosed, let reading, let processor = reading.processor else { return nil }
        return LiveActivity(priority: .ambient) {
            MeterLabel(symbolName: "cpu", value: processor)
        } trailing: {
            MeterLabel(symbolName: "memorychip", value: reading.memory.fraction)
        }
    }

    /// The apps that use the most of whatever the user is looking at.
    var apps: [AppUsage] {
        let apps = reading?.apps ?? []
        let sorted = switch settings.order {
        case .processor: apps.sorted { ($0.processor, $0.memory) > ($1.processor, $1.memory) }
        case .memory: apps.sorted { $0.memory > $1.memory }
        }
        return Array(sorted.prefix(Self.appLimit))
    }

    var isSampling: Bool { sampling != nil }

    public func activate() {
        isActive = true
        updateSampling()
    }

    public func deactivate() {
        isActive = false
        updateSampling()
        reading = nil
        processorHistory = []
        memoryHistory = []
    }

    public var contentHeight: CGFloat {
        228
    }

    public var widgetSizes: [WidgetSize] { [.medium, .small, .tall, .large] }

    public func makeWidget(_ size: WidgetSize) -> AnyView {
        AnyView(SystemWidget(module: self, size: size))
    }

    public func makeContentView() -> AnyView { AnyView(SystemMonitorView(module: self)) }

    public func makeSettingsView() -> AnyView? { AnyView(SystemMonitorSettingsView(module: self)) }

    func setVisible(_ isVisible: Bool, id: UUID, includingApps: Bool) {
        let old = visibleViews
        visibleViews[id] = isVisible ? includingApps : nil
        if visibleViews != old { updateSampling() }
    }

    /// Nothing is measured while nobody can see it.
    private func updateSampling() {
        sampling?.cancel()
        sampling = nil
        let isVisible = !visibleViews.isEmpty
        let includesApps = visibleViews.values.contains(true)
        guard isActive, isVisible || settings.showsWhenClosed else { return }
        let pause = isVisible ? interval.open : interval.closed
        sampling = Task { [weak self, sampler] in
            // The first sample only gives the later ones something to compare with.
            var wait = min(pause, .milliseconds(500))
            while !Task.isCancelled {
                let reading = await sampler.sample(includingApps: includesApps)
                guard !Task.isCancelled else { return }
                self?.show(reading)
                try? await Task.sleep(for: wait)
                wait = pause
            }
        }
    }

    private func show(_ reading: SystemReading) {
        self.reading = reading
        if let processor = reading.processor { processorHistory = Self.adding(processor, to: processorHistory) }
        memoryHistory = Self.adding(reading.memory.fraction, to: memoryHistory)
    }

    private static func adding(_ value: Double, to history: [Double]) -> [Double] {
        (history + [value]).suffix(historyLength)
    }
}

private struct MeterLabel: View {
    let symbolName: String
    let value: Double

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: symbolName).foregroundStyle(IslandPalette.accentTint)
            Text(value, format: .percent.precision(.fractionLength(0))).monospacedDigit()
        }
        .font(.system(size: 11, weight: .semibold))
        .fixedSize()
    }
}

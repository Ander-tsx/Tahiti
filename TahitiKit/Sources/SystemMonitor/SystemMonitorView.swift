import AppKit
import SwiftUI
import TahitiUI

struct SystemMonitorView: View {
    let module: SystemMonitorModule

    var body: some View {
        HStack(spacing: IslandMetrics.spacing) {
            Grid(horizontalSpacing: 8, verticalSpacing: 8) {
                GridRow {
                    tile(.processor)
                    tile(.memory)
                }
                GridRow {
                    tile(.network)
                    tile(.storage)
                }
                GridRow {
                    if module.reading?.battery != nil {
                        tile(.battery)
                        tile(.heat)
                    } else {
                        tile(.heat).gridCellColumns(2)
                    }
                }
            }
            AppList(module: module)
                .frame(width: 214)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onVisibilityChange { module.setVisible($1, id: $0, includingApps: true) }
    }

    private func tile(_ kind: SystemTile.Kind) -> some View {
        SystemTile(module: module, kind: kind).islandCard()
    }
}

/// One measurement, without a background.
struct SystemTile: View {
    enum Kind: Hashable {
        case processor, memory, network, storage, battery, heat
    }

    let module: SystemMonitorModule
    let kind: Kind

    private var reading: SystemReading? { module.reading }

    var body: some View {
        switch kind {
        case .processor: processorTile
        case .memory: memoryTile
        case .network: networkTile
        case .storage: storageTile
        case .battery: if let battery = reading?.battery { batteryTile(battery) }
        case .heat: heatTile
        }
    }

    private var processorTile: some View {
        MeterTile(title: "Processor", symbolName: "cpu", value: SystemFormat.percent(reading?.processor)) {
            Sparkline(values: module.processorHistory)
        }
    }

    private var memoryTile: some View {
        let memory = reading?.memory
        let isShort = (memory?.pressure ?? .normal) != .normal
        return MeterTile(
            title: "Memory", symbolName: "memorychip", tint: isShort ? IslandPalette.warm : IslandPalette.accentTint,
            value: memory.map { SystemFormat.memory($0.used) } ?? SystemFormat.unknown
        ) {
            Sparkline(values: module.memoryHistory, tint: isShort ? IslandPalette.warm : IslandPalette.accentTint)
        }
        .help(memory.map { memory in
            String(
                localized: "\(SystemFormat.memory(memory.total)) in total, \(SystemFormat.memory(memory.swap)) of swap"
            )
        } ?? "")
    }

    private var networkTile: some View {
        MeterTile(title: "Network", symbolName: "network", value: "") {
            HStack(spacing: 8) {
                TrafficLabel(title: "Download", symbolName: "arrow.down", rate: reading?.download)
                TrafficLabel(title: "Upload", symbolName: "arrow.up", rate: reading?.upload)
            }
        }
    }

    private var storageTile: some View {
        let storage = reading?.storage
        return MeterTile(
            title: "Storage", symbolName: "internaldrive",
            value: storage.map { String(localized: "\(SystemFormat.storage($0.free)) free") } ?? SystemFormat.unknown
        ) {
            LevelBar(value: storage?.usedFraction ?? 0, isHigh: (storage?.usedFraction ?? 0) > 0.9)
        }
    }

    private func batteryTile(_ battery: SystemReading.Battery) -> some View {
        MeterTile(
            title: "Battery", symbolName: battery.isCharging ? "battery.100percent.bolt" : "battery.75percent",
            value: SystemFormat.percent(battery.level)
        ) {
            Text(verbatim: batteryDetail(battery)).tileDetail()
        }
    }

    private func batteryDetail(_ battery: SystemReading.Battery) -> String {
        [
            battery.watts.map { SystemFormat.power($0) },
            battery.health.map { String(localized: "\(SystemFormat.percent($0)) health") },
        ].compactMap(\.self).joined(separator: " · ")
    }

    private var heatTile: some View {
        let heat = reading?.heat ?? .nominal
        let isHot = heat == .serious || heat == .critical
        return MeterTile(
            title: "Temperature", symbolName: "thermometer.medium",
            tint: isHot ? IslandPalette.warm : IslandPalette.accentTint, value: ""
        ) {
            Text(verbatim: SystemFormat.heat(heat)).tileDetail()
        }
    }
}

private struct MeterTile<Detail: View>: View {
    let title: LocalizedStringKey
    let symbolName: String
    var tint = IslandPalette.accentTint
    let value: String
    @ViewBuilder let detail: Detail
    @Environment(\.meterDensity) private var density

    var body: some View {
        VStack(alignment: .leading, spacing: density == .iconsOnly ? 3 : 5) {
            HStack(spacing: 5) {
                Image(systemName: symbolName)
                    .foregroundStyle(tint)
                    .frame(width: 14)
                if density != .iconsOnly {
                    Text(title).foregroundStyle(IslandPalette.secondary)
                }
                Spacer(minLength: 4)
                Text(verbatim: value)
                    .monospacedDigit()
                    .fontWeight(.semibold)
                    .foregroundStyle(IslandPalette.primary)
            }
            .font(.system(size: density == .tight ? 10 : 11, weight: .medium))
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            detail
                .frame(maxWidth: .infinity, minHeight: height, maxHeight: height, alignment: .leading)
        }
        .padding(.horizontal, density == .regular ? 10 : 7)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .help(title)
        .accessibilityElement(children: .combine)
    }

    private var height: CGFloat { density == .iconsOnly ? 13 : 15 }
}

/// How much room each measurement has.
enum MeterDensity {
    case regular, tight, iconsOnly
}

extension EnvironmentValues {
    @Entry var meterDensity = MeterDensity.regular
}

private extension Text {
    func tileDetail() -> some View {
        font(.system(size: 11).monospacedDigit())
            .foregroundStyle(IslandPalette.primary)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
    }
}

private struct TrafficLabel: View {
    let title: LocalizedStringKey
    let symbolName: String
    let rate: Double?

    var body: some View {
        HStack(spacing: 3) {
            Image(systemName: symbolName)
                .font(.system(size: 9, weight: .bold))
                .foregroundStyle(IslandPalette.secondary)
                .accessibilityLabel(title)
            Text(verbatim: rate.map(SystemFormat.rate) ?? SystemFormat.unknown).tileDetail()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// The recent past, with the newest value at the right.
struct Sparkline: View {
    private static let capacity = 40
    let values: [Double]
    var tint = IslandPalette.accentTint

    var body: some View {
        Canvas { context, size in
            guard values.count > 1 else { return }
            let step = size.width / Double(Self.capacity - 1)
            let start = size.width - Double(values.count - 1) * step
            let line = Path { path in
                path.addLines(values.enumerated().map { index, value in
                    CGPoint(x: start + Double(index) * step, y: 1 + (size.height - 2) * (1 - min(max(value, 0), 1)))
                })
            }
            var area = line
            area.addLine(to: CGPoint(x: size.width, y: size.height))
            area.addLine(to: CGPoint(x: start, y: size.height))
            context.fill(area, with: .linearGradient(
                Gradient(colors: [tint.opacity(0.4), tint.opacity(0.02)]),
                startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height)
            ))
            context.stroke(line, with: .color(tint), lineWidth: 1.5)
        }
        .accessibilityHidden(true)
    }
}

private struct LevelBar: View {
    let value: Double
    let isHigh: Bool

    var body: some View {
        Capsule()
            .fill(IslandPalette.fillHover)
            .overlay(alignment: .leading) {
                GeometryReader { proxy in
                    Capsule()
                        .fill(isHigh ? IslandPalette.warm : IslandPalette.accentTint)
                        .frame(width: proxy.size.width * min(max(value, 0), 1))
                }
            }
            .frame(height: 5)
            .accessibilityHidden(true)
    }
}

private struct AppList: View {
    @Bindable var module: SystemMonitorModule

    var body: some View {
        VStack(spacing: 6) {
            HStack(spacing: 2) {
                orderButton("Memory", .memory)
                orderButton("Processor", .processor)
                Spacer()
                Button("Activity Monitor", systemImage: "arrow.up.forward.app", action: openActivityMonitor)
                    .buttonStyle(IslandIconButtonStyle(size: CGSize(width: 24, height: 22)))
                    .font(.system(size: 11))
                    .help("Open Activity Monitor")
            }
            if module.apps.isEmpty {
                ProgressView()
                    .controlSize(.small)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView(showsIndicators: false) {
                    VStack(spacing: 3) {
                        ForEach(module.apps) { AppRow(app: $0, order: module.settings.order) }
                    }
                }
            }
        }
        .padding(8)
        .frame(maxHeight: .infinity)
        .islandCard()
    }

    private func orderButton(_ title: LocalizedStringKey, _ order: SystemMonitorSettings.Order) -> some View {
        let isSelected = module.settings.order == order
        return Button {
            module.settings.order = order
        } label: {
            Text(title)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(isSelected ? IslandPalette.primary : IslandPalette.secondary)
                .padding(.horizontal, 8)
                .frame(height: 22)
                .background(isSelected ? IslandPalette.fillHover : .clear, in: .capsule)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func openActivityMonitor() {
        NSWorkspace.shared.open(URL(filePath: "/System/Applications/Utilities/Activity Monitor.app"))
    }
}

private struct AppRow: View {
    let app: AppUsage
    let order: SystemMonitorSettings.Order

    var body: some View {
        HStack(spacing: 7) {
            Image(nsImage: NSWorkspace.shared.icon(forFile: app.path))
                .resizable()
                .frame(width: 16, height: 16)
                .accessibilityHidden(true)
            Text(verbatim: app.name)
                .lineLimit(1)
                .truncationMode(.middle)
            Spacer(minLength: 6)
            Text(verbatim: order == .memory ? SystemFormat.memory(app.memory) : SystemFormat.load(app.processor))
                .monospacedDigit()
                .foregroundStyle(IslandPalette.secondary)
                .fixedSize()
        }
        .font(.system(size: 11))
        .frame(height: 20)
        .accessibilityElement(children: .combine)
    }
}

enum SystemFormat {
    static let unknown = "–"

    static func percent(_ value: Double?) -> String {
        value?.formatted(.percent.precision(.fractionLength(0))) ?? unknown
    }

    /// May exceed 100%, because each core counts for 100.
    static func load(_ value: Double) -> String {
        value.formatted(.percent.precision(.fractionLength(value < 0.1 ? 1 : 0)))
    }

    static func memory(_ bytes: UInt64) -> String {
        Int64(clamping: bytes).formatted(.byteCount(style: .memory, spellsOutZero: false))
    }

    static func storage(_ bytes: Int64) -> String {
        let gigabyte: Int64 = 1_000_000_000
        // Decimals of a gigabyte only add noise here.
        let rounded = bytes > 10 * gigabyte ? (bytes / gigabyte) * gigabyte : bytes
        return rounded.formatted(.byteCount(style: .file))
    }

    static func rate(_ bytesPerSecond: Double) -> String {
        let bytes = Int64(max(bytesPerSecond, 0) / 1000) * 1000
        let units: ByteCountFormatStyle.Units = bytes < 1_000_000 ? .kb : [.mb, .gb]
        return bytes.formatted(.byteCount(style: .file, allowedUnits: units, spellsOutZero: false)) + "/s"
    }

    static func power(_ watts: Double) -> String {
        Measurement(value: watts, unit: UnitPower.watts)
            .formatted(.measurement(width: .abbreviated, numberFormatStyle: .number.precision(.fractionLength(1))))
    }

    static func heat(_ state: ProcessInfo.ThermalState) -> String {
        switch state {
        case .fair: String(localized: "Slightly warm")
        case .serious: String(localized: "Hot, slowing down")
        case .critical: String(localized: "Too hot")
        default: String(localized: "Normal")
        }
    }
}

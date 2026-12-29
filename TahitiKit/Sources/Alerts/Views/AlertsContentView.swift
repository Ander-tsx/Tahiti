import SwiftUI
import TahitiUI

struct AlertsContentView: View {
    let module: AlertsModule

    private var status: StatusModel { module.status }

    var body: some View {
        HStack(spacing: IslandMetrics.spacing) {
            Grid(horizontalSpacing: IslandMetrics.spacing, verticalSpacing: IslandMetrics.spacing) {
                if status.power?.battery != nil {
                    GridRow {
                        tile(.battery)
                        tile(.power)
                    }
                    GridRow {
                        tile(.output)
                        tile(.network)
                    }
                } else {
                    GridRow {
                        tile(.power)
                        tile(.network)
                    }
                    GridRow { tile(.output).gridCellColumns(2) }
                }
            }
            AlertHistory(records: module.history) { module.clearHistory() }
                .frame(width: 216)
        }
    }

    private func tile(_ kind: StatusTile.Kind) -> some View {
        StatusTile(module: module, kind: kind).islandCard()
    }
}

/// One reading of the Mac, without a background.
struct StatusTile: View {
    enum Kind: Hashable {
        case battery, power, output, network

        /// The most useful first.
        static func available(hasBattery: Bool) -> [Kind] {
            hasBattery ? [.battery, .network, .output, .power] : [.network, .output, .power]
        }
    }

    let module: AlertsModule
    let kind: Kind

    private var status: StatusModel { module.status }

    var body: some View {
        switch kind {
        case .battery: if let battery = status.power?.battery { batteryTile(battery) }
        case .power: powerTile
        case .output: outputTile
        case .network: networkTile
        }
    }

    private func batteryTile(_ battery: PowerReading.Battery) -> some View {
        StatusTileLayout(
            title: "Battery",
            symbolName: battery.symbolName,
            tint: isLow(battery) ? IslandPalette.warm : IslandPalette.accentTint,
            value: StatusFormat.percent(battery.level),
            detail: batteryDetail(battery)
        )
    }

    private func isLow(_ battery: PowerReading.Battery) -> Bool {
        status.power?.isOnBattery == true && battery.level <= module.settings.lowBatteryLevel
    }

    private func batteryDetail(_ battery: PowerReading.Battery) -> String {
        if status.power?.isOnBattery == true {
            return battery.minutesRemaining.map { String(localized: "\(StatusFormat.minutes($0)) left") }
                ?? String(localized: "Estimating time…")
        }
        if battery.isFull { return String(localized: "Fully charged") }
        guard battery.isCharging else { return String(localized: "Not charging") }
        return battery.minutesRemaining.map { String(localized: "Full in \(StatusFormat.minutes($0))") }
            ?? String(localized: "Charging")
    }

    private var powerTile: some View {
        let isOnBattery = status.power?.isOnBattery == true
        return StatusTileLayout(
            title: "Power",
            symbolName: isOnBattery ? "powerplug" : "powerplug.fill",
            tint: isOnBattery ? IslandPalette.secondary : IslandPalette.accentTint,
            value: isOnBattery ? String(localized: "On battery") : String(localized: "Plugged in"),
            detail: status.power?.adapterWatts.map { String(localized: "\($0) W adapter") }
        )
    }

    private var outputTile: some View {
        StatusTileLayout(
            title: "Sound output",
            symbolName: status.output?.symbolName ?? "speaker.slash.fill",
            tint: status.output == nil ? IslandPalette.secondary : IslandPalette.accentTint,
            value: status.output?.name ?? String(localized: "No output")
        )
    }

    private var networkTile: some View {
        StatusTileLayout(
            title: "Network",
            symbolName: (status.network ?? .other).symbolName,
            tint: status.network == .offline ? IslandPalette.warm : IslandPalette.accentTint,
            value: status.network?.title ?? String(localized: "Checking…")
        )
    }
}

private struct StatusTileLayout: View {
    let title: LocalizedStringKey
    let symbolName: String
    let tint: Color
    let value: String
    var detail: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            HStack(spacing: 6) {
                Image(systemName: symbolName)
                    .foregroundStyle(tint)
                Text(title)
                    .foregroundStyle(IslandPalette.secondary)
            }
            .font(.system(size: 11, weight: .medium))
            Spacer(minLength: 0)
            Text(value)
                .font(.system(size: 14, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(IslandPalette.primary)
                .lineLimit(detail == nil ? 2 : 1)
                .minimumScaleFactor(0.85)
            if let detail {
                Text(detail)
                    .font(.system(size: 11))
                    .monospacedDigit()
                    .foregroundStyle(IslandPalette.secondary)
                    .lineLimit(1)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

private struct AlertHistory: View {
    let records: [AlertRecord]
    let clear: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("Recent")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(IslandPalette.primary)
                Spacer()
                if !records.isEmpty {
                    Button("Clear", action: clear)
                        .buttonStyle(.plain)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(IslandPalette.secondary)
                }
            }
            if records.isEmpty {
                Text("Alerts you receive appear here.")
                    .font(.system(size: 11))
                    .foregroundStyle(IslandPalette.tertiary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVStack(spacing: 8) {
                        ForEach(records, content: AlertRow.init)
                    }
                }
                .scrollBounceBehavior(.basedOnSize)
            }
        }
        .padding(12)
        .frame(maxHeight: .infinity)
        .islandCard()
    }
}

private struct AlertRow: View {
    let record: AlertRecord

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: record.symbolName)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(record.isWarning ? IslandPalette.warm : IslandPalette.accentTint)
                .frame(width: 20)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                Text(verbatim: record.title)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(IslandPalette.primary)
                Text(verbatim: subtitle)
                    .font(.system(size: 10))
                    .foregroundStyle(IslandPalette.secondary)
            }
            .lineLimit(1)
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
    }

    private var subtitle: String {
        let isToday = Calendar.current.isDateInToday(record.date)
        let time = record.date.formatted(date: isToday ? .omitted : .abbreviated, time: .shortened)
        return [record.detail, time].compactMap(\.self).joined(separator: " · ")
    }
}

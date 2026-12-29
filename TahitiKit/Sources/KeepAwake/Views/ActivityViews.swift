import SwiftUI
import TahitiUI

struct ActivitySymbol: View {
    let name: String
    let tint: Color

    var body: some View {
        Image(systemName: name)
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(tint)
    }
}

struct SessionActivityDetail: View {
    let session: AwakeSession

    var body: some View {
        if let end = session.endDate {
            TimelineView(CountdownSchedule(end: end)) { timeline in
                Text(AwakeFormat.remaining(until: end, from: timeline.date))
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(IslandPalette.primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
        } else if case let .whileRunning(apps) = session.plan, let app = apps.first {
            AppIcon(app: app, size: 16)
        } else {
            ActivitySymbol(name: "infinity", tint: IslandPalette.secondary)
                .accessibilityLabel("Until you turn it off")
        }
    }
}

struct AppIcon: View {
    let app: RunningApp
    let size: CGFloat

    var body: some View {
        icon
            .resizable()
            .frame(width: size, height: size)
            .accessibilityLabel(Text(verbatim: app.name))
    }

    private var icon: Image {
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: app.id) else {
            return Image(systemName: "app.fill")
        }
        return Image(nsImage: NSWorkspace.shared.icon(forFile: url.path(percentEncoded: false)))
    }
}

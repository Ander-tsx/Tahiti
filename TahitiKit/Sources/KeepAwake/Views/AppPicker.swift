import SwiftUI
import TahitiUI

/// Chooses the apps for a session that lasts while any of them runs.
struct AppPicker: View {
    let apps: [RunningApp]
    let current: AwakeSession.Plan?
    let start: (AwakeSession.Plan) -> Void
    @State private var selection: Set<String>

    init(apps: [RunningApp], current: AwakeSession.Plan?, start: @escaping (AwakeSession.Plan) -> Void) {
        self.apps = apps
        self.current = current
        self.start = start
        let chosen: [RunningApp] = if case let .whileRunning(apps) = current { apps } else { [] }
        _selection = State(initialValue: Set(chosen.map(\.id)))
    }

    var body: some View {
        if apps.isEmpty {
            Text("Open an app to choose it here")
                .font(.system(size: 11))
                .foregroundStyle(IslandPalette.secondary)
        } else {
            VStack(spacing: 6) {
                ScrollView(.horizontal) {
                    HStack(spacing: 4) {
                        ForEach(apps, content: appButton)
                    }
                }
                .scrollIndicators(.never)
                HStack {
                    Text(caption)
                        .font(.system(size: 11))
                        .foregroundStyle(IslandPalette.secondary)
                        .lineLimit(1)
                    Spacer(minLength: 8)
                    Button("Start") { start(plan) }
                        .buttonStyle(IslandButtonStyle())
                        .disabled(chosen.isEmpty || current == plan)
                }
            }
        }
    }

    private var chosen: [RunningApp] { apps.filter { selection.contains($0.id) } }
    private var plan: AwakeSession.Plan { .whileRunning(chosen) }

    private var caption: String {
        chosen.isEmpty ? String(localized: "Choose one or more apps") : AwakeFormat.names(chosen)
    }

    private func appButton(_ app: RunningApp) -> some View {
        let isSelected = selection.contains(app.id)
        return Button {
            if isSelected { selection.remove(app.id) } else { selection.insert(app.id) }
        } label: {
            AppIcon(app: app, size: 28)
                .padding(4)
                .background(isSelected ? IslandPalette.accent.opacity(0.3) : .clear, in: .rect(cornerRadius: 9))
                .overlay {
                    RoundedRectangle(cornerRadius: 9)
                        .strokeBorder(isSelected ? IslandPalette.accentTint : .clear, lineWidth: 1.5)
                }
        }
        .buttonStyle(.plain)
        .help(Text(verbatim: app.name))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

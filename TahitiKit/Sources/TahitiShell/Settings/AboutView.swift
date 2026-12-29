import SwiftUI

struct AboutView: View {
    private static let repository = URL(string: "https://github.com/Ander-tsx/Tahiti")

    var body: some View {
        VStack(spacing: 6) {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable()
                .frame(width: 96, height: 96)
                .accessibilityHidden(true)
            Text(verbatim: "Tahiti")
                .font(.title.weight(.semibold))
            if let version {
                Text("Version \(version)")
                    .foregroundStyle(.secondary)
                    .textSelection(.enabled)
            }
            Text("An island for your Mac that also keeps it awake.")
                .padding(.top, 8)
            if let repository = Self.repository {
                Link("View on GitHub", destination: repository)
                    .padding(.top, 8)
            }
            Text("Open source under the MIT License")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .padding(.top, 12)
            Text("MP3 files are created with [LAME](https://lame.sourceforge.io), under the LGPL.")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .padding(32)
    }

    private var version: String? {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
    }
}

import SwiftUI
import TahitiUI

/// A lagoon at sunset with a small island hanging from the top of a screen.
struct WelcomeHero: View {
    /// What the island shows.
    let symbolNames: [String]
    @State var isOpen = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack(alignment: .top) {
            LinearGradient(
                stops: [
                    .init(color: Color(red: 0.98, green: 0.52, blue: 0.42), location: 0),
                    .init(color: Color(red: 1.0, green: 0.74, blue: 0.50), location: 0.52),
                    .init(color: Color(red: 0.32, green: 0.80, blue: 0.77), location: 0.66),
                    .init(color: Color(red: 0.05, green: 0.48, blue: 0.58), location: 1),
                ],
                startPoint: .top, endPoint: .bottom
            )
            GeometryReader { proxy in
                // Half of the sun is above the horizon.
                let horizon = proxy.size.height * 0.62
                let size = proxy.size.height * 0.46
                Circle()
                    .fill(Color(red: 1, green: 0.95, blue: 0.82))
                    .frame(width: size, height: size)
                    .frame(width: proxy.size.width, height: horizon + size * 0.1, alignment: .bottom)
                    .offset(y: size * 0.4)
                    .frame(height: horizon, alignment: .top)
                    .clipped()
            }
            island
                .padding(.top, 20)
        }
        .clipped()
        .accessibilityHidden(true)
        .task {
            try? await Task.sleep(for: .milliseconds(450))
            withAnimation(reduceMotion ? nil : IslandMotion.morph) { isOpen = true }
        }
    }

    private var island: some View {
        HStack(spacing: 15) {
            ForEach(Array(symbolNames.enumerated()), id: \.element) { index, name in
                if index == 1, symbolNames.count == 2 { Spacer() }
                Image(systemName: name)
                    .foregroundStyle(index.isMultiple(of: 2) ? IslandPalette.warm : IslandPalette.accentTint)
                    .transition(.scale.combined(with: .opacity))
            }
        }
        .font(.system(size: 14, weight: .semibold))
        .opacity(isOpen ? 1 : 0)
        .padding(.horizontal, 17)
        .frame(minWidth: isOpen ? 196 : 84, maxWidth: isOpen ? nil : 84)
        .frame(height: 38)
        .fixedSize()
        .background(.black, in: .capsule(style: .circular))
        .shadow(color: .black.opacity(0.25), radius: 10, y: 5)
        .animation(reduceMotion ? nil : IslandMotion.morph, value: symbolNames)
    }
}

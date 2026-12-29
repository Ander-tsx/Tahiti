import SwiftUI
import TahitiUI

/// A lagoon at sunset with a small island hanging from the top of a screen.
struct WelcomeHero: View {
    @State private var isOpen = false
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
            Circle()
                .fill(Color(red: 1, green: 0.95, blue: 0.82))
                .frame(width: 84, height: 84)
                .offset(y: 74)
                .mask(alignment: .top) { Rectangle().frame(width: 200, height: 108) }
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
        HStack {
            Image(systemName: "sun.horizon.fill")
                .foregroundStyle(IslandPalette.warm)
            Spacer()
            Image(systemName: "cup.and.saucer.fill")
                .foregroundStyle(IslandPalette.accentTint)
        }
        .font(.system(size: 15, weight: .semibold))
        .opacity(isOpen ? 1 : 0)
        .padding(.horizontal, 15)
        .frame(width: isOpen ? 196 : 84, height: 36)
        .background(.black, in: .capsule(style: .circular))
        .shadow(color: .black.opacity(0.25), radius: 10, y: 5)
    }
}

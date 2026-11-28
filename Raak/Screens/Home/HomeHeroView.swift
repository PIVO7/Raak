import SwiftUI

/// Het anker van het startscherm: Okki zweeft boven de golven met zijn
/// zeilbootje. Tikken laat hem even juichen, puur voor de fun.
struct HomeHeroView: View {
    @Environment(\.metrics) private var m

    @State private var cheering = false
    @State private var cheerCount = 0

    var body: some View {
        Button(action: cheer) {
            OkkiView(mood: cheering ? .cheer : .idle, size: m.discSize * 2.6)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Okki")
        .accessibilityHint("Tik om Okki te laten juichen")
    }

    private func cheer() {
        cheerCount += 1
        let mine = cheerCount
        cheering = true
        SoundPlayer.shared.play(.score)
        Task {
            try? await Task.sleep(for: .seconds(1.6))
            // Alleen onze eigen tik afsluiten, niet een nieuwere.
            if cheerCount == mine {
                cheering = false
            }
        }
    }
}

#Preview {
    HomeHeroView()
        .padding(40)
        .background(AppTheme.cream)
        .appMetrics()
}

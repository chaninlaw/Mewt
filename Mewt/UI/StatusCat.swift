import SwiftUI

/// The cat as it is right now, in the popover and floating on screen. Its
/// own view so level updates redraw the cat and nothing around it.
struct StatusCat: View {
    @Environment(AppState.self) private var appState
    let size: CGFloat

    var body: some View {
        if appState.mics.isEmpty {
            Image("cat").renderingMode(.template).resizable()
                .foregroundStyle(Theme.faint)
                .frame(width: size, height: size)
        } else {
            MascotView(
                pack: appState.catalog.currentPack(),
                resources: appState.catalog.currentResources(),
                status: appState.status,
                amplitude: appState.smoothedAmplitude,
                size: size
            )
        }
    }
}

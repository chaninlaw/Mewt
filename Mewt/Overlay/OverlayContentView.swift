import Observation
import SwiftUI

@Observable
@MainActor
final class OverlayHover {
    var isInside = false
}

/// The floating cat on a dark disc, so it reads on any wallpaper or video.
/// Render-only: `OverlayMouseTrackerView` handles the mouse.
struct OverlayContentView: View {
    @Environment(AppState.self) private var appState
    let hover: OverlayHover

    static let panelSize: CGFloat = 104
    private static let discSize: CGFloat = 88
    private static let closeSize: CGFloat = 24
    /// Top-leading corner, like a window's close button.
    static let closeButtonFrame = CGRect(x: 4, y: 4, width: closeSize, height: closeSize)

    var body: some View {
        ZStack(alignment: .topLeading) {
            // The hidden panel stays mounted; don't redraw it per level update.
            if appState.overlayVisible {
                StatusCat(size: 56)
                    .frame(width: Self.discSize, height: Self.discSize)
                    .background(Theme.background, in: .circle)
                    .overlay(Circle().strokeBorder(Theme.faint, lineWidth: 1))
                    .shadow(color: .black.opacity(0.35), radius: 4, y: 2)
                    .frame(width: Self.panelSize, height: Self.panelSize)
                if hover.isInside {
                    Image(systemName: "xmark")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(Theme.ink)
                        .frame(width: Self.closeSize, height: Self.closeSize)
                        .background(Theme.text, in: .circle)
                        .offset(x: Self.closeButtonFrame.minX, y: Self.closeButtonFrame.minY)
                }
            }
        }
        .frame(width: Self.panelSize, height: Self.panelSize)
        .environment(\.colorScheme, .dark)
        // One VoiceOver element: the clicks are handled in AppKit, so the
        // actions have to be spelled out.
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Mewt")
        .accessibilityValue(appState.mics.isEmpty ? "No microphone" : appState.status.label)
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { appState.toggleMute() }
        .accessibilityAction(named: "Remove from screen") { appState.overlayVisible = false }
    }
}

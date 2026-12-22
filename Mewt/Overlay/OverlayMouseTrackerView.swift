import AppKit
import SwiftUI

/// Hosts the floating cat and handles its mouse input in AppKit: click,
/// drag, and the close button that appears under the pointer.
@MainActor
final class OverlayMouseTrackerView<Content: View>: NSHostingView<Content> {
    var onClick: () -> Void = {}
    var onClose: () -> Void = {}
    /// Screen coordinates, y up: where the press began, where it is now.
    var onDrag: (_ start: CGPoint, _ current: CGPoint) -> Void = { _, _ in }
    var onDrop: () -> Void = {}
    var onHover: (Bool) -> Void = { _ in }
    /// Where the close button is, in this view's coordinates.
    var closeButtonFrame: CGRect = .zero

    /// Accept the first click even though the panel is never key, so the
    /// meeting app keeps focus.
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func mouseDown(with event: NSEvent) {
        guard let window else { return }
        let pressedClose = closeButtonFrame.contains(convert(event.locationInWindow, from: nil))
        if MouseDrag.track(in: window, onDrag: onDrag) {
            onDrop()
            // Enter and exit events were swallowed while tracking.
            onHover(window.frame.contains(NSEvent.mouseLocation))
        } else if pressedClose {
            onClose()
        } else {
            onClick()
        }
    }

    // SwiftUI's `onHover` stays silent in a panel that is never key.
    private var hoverArea: NSTrackingArea?

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let hoverArea { removeTrackingArea(hoverArea) }
        let area = NSTrackingArea(
            rect: .zero, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect], owner: self
        )
        addTrackingArea(area)
        hoverArea = area
    }

    override func mouseEntered(with event: NSEvent) {
        super.mouseEntered(with: event)
        if event.trackingArea === hoverArea { onHover(true) }
    }

    override func mouseExited(with event: NSEvent) {
        super.mouseExited(with: event)
        if event.trackingArea === hoverArea { onHover(false) }
    }
}

import AppKit

/// Follows one press of the mouse until it is released.
///
/// SwiftUI's `DragGesture` dropped frames when it moved a window, so this
/// runs AppKit's own tracking loop instead. The loop keeps receiving events
/// for the window the press began in, even once that window is invisible,
/// which is what lets the cat be carried out of the popover in one motion.
@MainActor
enum MouseDrag {
    /// Movement below this is a click with a shaky hand.
    static let threshold: CGFloat = 4

    /// - Parameters:
    ///   - location: cursor in screen coordinates (y up). Read live rather
    ///     than from the event, whose window-relative point lags behind a
    ///     window that moves with the cursor.
    ///   - onDrag: called with where the press began and where the cursor is.
    /// - Returns: whether the press became a drag.
    static func track(
        in window: NSWindow,
        location: () -> CGPoint = { NSEvent.mouseLocation },
        onDrag: (_ start: CGPoint, _ current: CGPoint) -> Void
    ) -> Bool {
        let start = location()
        var didDrag = false
        window.trackEvents(
            matching: [.leftMouseDragged, .leftMouseUp],
            timeout: NSEvent.foreverDuration,
            mode: .eventTracking
        ) { event, stop in
            guard let event else { return }
            if event.type == .leftMouseUp {
                stop.pointee = true
                return
            }
            let current = location()
            if abs(current.x - start.x) > threshold || abs(current.y - start.y) > threshold {
                didDrag = true
            }
            if didDrag { onDrag(start, current) }
        }
        return didDrag
    }
}

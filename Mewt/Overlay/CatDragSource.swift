import AppKit
import SwiftUI

/// What to do while the popover's cat is dragged onto the screen.
struct CatDragHandler {
    var onDrag: @MainActor (_ cursor: CGPoint) -> Void
    var onDrop: @MainActor () -> Void
}

extension EnvironmentValues {
    /// Set by `TrayController`. `nil` (previews, screenshots) means the cat
    /// stays put.
    @Entry var catDragHandler: CatDragHandler?
}

/// Invisible layer over the popover's cat that picks it up.
struct CatDragSource: NSViewRepresentable {
    let handler: CatDragHandler

    func makeNSView(context: Context) -> CatDragSourceView {
        let view = CatDragSourceView()
        view.toolTip = "Drag the cat out to keep it on screen"
        return view
    }

    func updateNSView(_ view: CatDragSourceView, context: Context) {
        view.handler = handler
    }
}

final class CatDragSourceView: NSView {
    var handler: CatDragHandler?
    /// Replaced in tests, which can't move the real cursor.
    var location: () -> CGPoint = { NSEvent.mouseLocation }

    override var mouseDownCanMoveWindow: Bool { false }

    override func resetCursorRects() {
        addCursorRect(bounds, cursor: .openHand)
    }

    override func mouseDown(with event: NSEvent) {
        guard let window, let handler else { return }
        let didDrag = MouseDrag.track(in: window, location: location) { _, cursor in
            handler.onDrag(cursor)
        }
        if didDrag { handler.onDrop() }
    }
}

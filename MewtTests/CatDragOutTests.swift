import AppKit
import SwiftUI
import Testing
@testable import Mewt

/// Carries the cat out of a real popover with synthetic mouse events. The
/// real cursor can't be moved from a test, so its position is injected.
@Suite("Dragging the cat out of the popover", .serialized)
@MainActor
struct CatDragOutTests {
    private func makeOverlay() -> (AppState, OverlayWindowController, UserDefaults) {
        let defaults = UserDefaults(suiteName: "CatDragOutTests.\(UUID().uuidString)")!
        let app = AppState(
            muteController: MockMuteController(), levelMonitor: MockAudioLevelMonitor(),
            hotkeys: MockHotkeys(), defaults: defaults
        )
        let overlay = OverlayWindowController(appState: app, defaults: defaults)
        overlay.install()
        return (app, overlay, defaults)
    }

    private func post(_ type: NSEvent.EventType, to window: NSWindow) throws {
        let event = try #require(NSEvent.mouseEvent(
            with: type, location: .zero, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
            windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1
        ))
        NSApp.postEvent(event, atStart: false)
    }

    @Test("One drag hides the popover, floats the cat and remembers the spot")
    func dragOut() throws {
        let (app, overlay, defaults) = makeOverlay()
        #expect(!overlay.panel.isVisible)

        let screen = try #require(NSScreen.main).visibleFrame
        let anchor = NSWindow(
            contentRect: NSRect(x: screen.midX, y: screen.maxY - 40, width: 30, height: 20),
            styleMask: .borderless, backing: .buffered, defer: false
        )
        anchor.isReleasedWhenClosed = false
        anchor.orderFrontRegardless()
        defer { anchor.close(); overlay.panel.orderOut(nil) }

        let source = CatDragSourceView(frame: NSRect(x: 0, y: 0, width: 124, height: 124))
        let popover = NSPopover()
        popover.behavior = .transient
        popover.animates = false
        popover.contentViewController = NSViewController()
        popover.contentViewController?.view = source
        popover.show(relativeTo: anchor.contentView!.bounds, of: anchor.contentView!, preferredEdge: .minY)
        let window = try #require(source.window)

        let start = CGPoint(x: screen.midX, y: screen.midY)
        var path = [start, CGPoint(x: start.x + 60, y: start.y - 40), CGPoint(x: start.x + 200, y: start.y - 150)]
        let end = path[2]
        source.location = { path.count > 1 ? path.removeFirst() : path[0] }

        var shownWhileCarried: [Bool] = []
        source.handler = CatDragHandler(
            onDrag: { cursor in
                window.alphaValue = 0
                overlay.carry(to: cursor)
                shownWhileCarried.append(popover.isShown && overlay.panel.isVisible)
            },
            onDrop: { overlay.drop(); popover.close() }
        )

        try post(.leftMouseDragged, to: window)
        try post(.leftMouseDragged, to: window)
        try post(.leftMouseUp, to: window)
        source.mouseDown(with: NSEvent())

        #expect(shownWhileCarried == [true, true])
        #expect(!popover.isShown)
        #expect(app.overlayVisible)
        let frame = overlay.panel.frame
        #expect(abs(frame.midX - end.x) <= 1 && abs(frame.midY - end.y) <= 1)
        #expect(defaults.object(forKey: "overlay.frame.x") as? Double == Double(frame.minX))
    }

    @Test("A click with a shaky hand is not a drag")
    func shakyClick() throws {
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 50, height: 50), styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.orderFrontRegardless()
        defer { window.close() }
        var path = [CGPoint(x: 10, y: 10), CGPoint(x: 12, y: 13)]
        try post(.leftMouseDragged, to: window)
        try post(.leftMouseUp, to: window)
        let didDrag = MouseDrag.track(in: window, location: { path.removeFirst() }) { _, _ in
            Issue.record("moved")
        }
        #expect(!didDrag)
    }

    @Test("Showing and hiding follows the setting")
    func visibility() async throws {
        let (app, overlay, _) = makeOverlay()
        app.overlayVisible = true
        try await Task.sleep(for: .milliseconds(100))
        #expect(overlay.panel.isVisible)
        app.overlayVisible = false
        try await Task.sleep(for: .milliseconds(100))
        #expect(!overlay.panel.isVisible)
    }
}

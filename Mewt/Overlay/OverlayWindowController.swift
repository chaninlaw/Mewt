import AppKit
import Observation
import SwiftUI

/// Owns the cat that floats on screen. Installed once at launch; shows and
/// hides with `AppState.overlayVisible`.
///
/// Geometry rules live in the pure `OverlayPosition`; this is the AppKit
/// glue on top (screens, panel, UserDefaults).
@MainActor
final class OverlayWindowController {
    private let appState: AppState
    private let defaults: UserDefaults
    private let hover = OverlayHover()
    let panel: OverlayWindow

    private static let originXKey = "overlay.frame.x"
    private static let originYKey = "overlay.frame.y"
    private static let displayIDKey = "overlay.frame.displayID"

    /// Panel origin when the current drag began; `nil` between drags.
    private var dragStartOrigin: CGPoint?
    private var screenObserver: (any NSObjectProtocol)?

    init(appState: AppState, defaults: UserDefaults = .standard) {
        self.appState = appState
        self.defaults = defaults
        let size = OverlayContentView.panelSize
        self.panel = OverlayWindow(contentRect: NSRect(x: 0, y: 0, width: size, height: size))
    }

    deinit {
        if let screenObserver { NotificationCenter.default.removeObserver(screenObserver) }
    }

    func install() {
        let tracker = OverlayMouseTrackerView(
            rootView: OverlayContentView(hover: hover).environment(appState)
        )
        // The panel decides its size, not SwiftUI.
        tracker.sizingOptions = []
        tracker.closeButtonFrame = OverlayContentView.closeButtonFrame
        tracker.onClick = { [weak self] in self?.appState.toggleMute() }
        tracker.onClose = { [weak self] in self?.appState.overlayVisible = false }
        tracker.onDrag = { [weak self] start, current in self?.drag(from: start, to: current) }
        tracker.onDrop = { [weak self] in self?.drop() }
        tracker.onHover = { [weak self] in self?.hover.isInside = $0 }
        panel.contentView = tracker

        restorePosition()
        applyVisibility()
        observeVisibility()

        // A display was unplugged, added or resized. The saved spot is kept,
        // so the cat goes back when its display does.
        screenObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, self.dragStartOrigin == nil else { return }
                self.restorePosition()
            }
        }
    }

    // MARK: - Carried out of the popover

    /// Shows the cat centered under the cursor, wherever it is now.
    func carry(to cursor: CGPoint) {
        dragStartOrigin = panel.frame.origin
        let size = panel.frame.size
        move(to: CGPoint(x: cursor.x - size.width / 2, y: cursor.y - size.height / 2), cursor: cursor)
        guard !appState.overlayVisible || !panel.isVisible else { return }
        appState.overlayVisible = true
        // Now, not when the observation fires: the cat is in hand.
        applyVisibility()
    }

    /// Ends any drag and remembers the spot.
    func drop() {
        dragStartOrigin = nil
        savePosition()
    }

    // MARK: - Dragging

    private func drag(from start: CGPoint, to current: CGPoint) {
        let origin = dragStartOrigin ?? panel.frame.origin
        dragStartOrigin = origin
        move(
            to: CGPoint(x: origin.x + current.x - start.x, y: origin.y + current.y - start.y),
            cursor: current
        )
    }

    private func move(to origin: CGPoint, cursor: CGPoint) {
        panel.setFrameOrigin(OverlayPosition.dragged(
            to: origin, cursor: cursor, size: panel.frame.size, screens: Self.screens
        ))
    }

    // MARK: - Visibility

    /// `withObservationTracking` is single-fire, so re-arm on every change.
    private func observeVisibility() {
        withObservationTracking { [weak self] in
            _ = self?.appState.overlayVisible
        } onChange: { [weak self] in
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.applyVisibility()
                self.observeVisibility()
            }
        }
    }

    private func applyVisibility() {
        if appState.overlayVisible {
            // The panel never becomes key, and the app is rarely active.
            panel.orderFrontRegardless()
        } else {
            panel.orderOut(nil)
            hover.isInside = false
        }
    }

    // MARK: - Position

    private func savePosition() {
        let origin = panel.frame.origin
        defaults.set(Double(origin.x), forKey: Self.originXKey)
        defaults.set(Double(origin.y), forKey: Self.originYKey)
        // Int, because property lists have no unsigned type.
        defaults.set(panel.screen.flatMap(Self.displayID).map { Int($0) }, forKey: Self.displayIDKey)
    }

    private func restorePosition() {
        var saved: OverlayPosition?
        if let x = defaults.object(forKey: Self.originXKey) as? Double,
           let y = defaults.object(forKey: Self.originYKey) as? Double {
            let id = (defaults.object(forKey: Self.displayIDKey) as? Int).flatMap(UInt32.init(exactly:))
            saved = OverlayPosition(origin: CGPoint(x: x, y: y), displayID: id)
        }
        guard let origin = OverlayPosition.restored(saved, size: panel.frame.size, screens: Self.screens)
        else { return }
        panel.setFrameOrigin(origin)
    }

    private static var screens: [OverlayPosition.Screen] {
        NSScreen.screens.map {
            OverlayPosition.Screen(displayID: displayID(of: $0), frame: $0.frame, visibleFrame: $0.visibleFrame)
        }
    }

    private static func displayID(of screen: NSScreen) -> UInt32? {
        let key = NSDeviceDescriptionKey("NSScreenNumber")
        return (screen.deviceDescription[key] as? NSNumber)?.uint32Value
    }
}

import AppKit
import Observation
import SwiftUI

/// Owns the menu-bar `NSStatusItem` and the popover that previously came
/// from SwiftUI's `MenuBarExtra`. We migrated off `MenuBarExtra` because
/// it does not surface right-click events separately from left-click —
/// and Phase 2 needs right-click as a quick mute toggle.
///
/// Click routing lives in `TrayClickRouter` (pure, unit-tested). This
/// controller is the AppKit glue: it reads `NSApp.currentEvent`, maps to
/// a `TrayClickRouter.Click`, and forwards.
@MainActor
final class TrayController {
    private let appState: AppState
    private let tipStore: TipStore
    private let overlay: OverlayWindowController
    private var statusItem: NSStatusItem?
    private let popover = NSPopover()

    private var shownCat: MenuBarCat?

    /// Popover behavior saved while a purchase sheet pins it open.
    private var behaviorBeforePin: NSPopover.Behavior?

    init(appState: AppState, tipStore: TipStore, overlay: OverlayWindowController) {
        self.appState = appState
        self.tipStore = tipStore
        self.overlay = overlay
    }

    /// Creates the status item, wires the button's click handler, mounts
    /// `ContentView` into the popover, and starts observing
    /// `appState.status` so the menu-bar symbol stays in sync.
    func install() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem = item

        if let button = item.button {
            button.target = self
            button.action = #selector(handleClick(_:))
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        }

        popover.behavior = .transient
        popover.appearance = NSAppearance(named: .darkAqua)
        popover.hasFullSizeContent = true
        // Drive popover sizing from the hosting controller's preferred
        // content size, not by pre-setting `popover.contentSize`. The
        // pre-set + hosting-controller combo triggers AppKit's recursive
        // layout warning on first launch ("It's not legal to call
        // -layoutSubtreeIfNeeded on a view which is already being laid
        // out"): the popover schedules a layout against the placeholder
        // size, then the hosting controller asks SwiftUI for its preferred
        // size mid-pass and re-enters layout. `.preferredContentSize`
        // makes the hosting controller publish ideal-size changes through
        // the proper AppKit channels, breaking the cycle.
        let host = NSHostingController(
            rootView: ContentView()
                .environment(appState)
                .environment(tipStore)
                .environment(\.catDragHandler, CatDragHandler(
                    onDrag: { [weak self] cursor in self?.carryCatOut(to: cursor) },
                    onDrop: { [weak self] in self?.dropCat() }
                ))
        )
        host.sizingOptions = .preferredContentSize
        popover.contentViewController = host

        // The StoreKit sheet / Apple Account prompt takes focus, which
        // closes a `.transient` popover mid-purchase. Attach the sheet to
        // the popover's window and hold the popover open until it's done.
        tipStore.presentationWindow = { [weak self] in
            self?.popoverWindow
        }
        tipStore.setPopoverPinned = { [weak self] pinned in
            self?.setPopoverPinned(pinned)
        }

        updateButton()
        observeStatus()
    }

    @objc private func handleClick(_ sender: Any?) {
        guard let event = NSApp.currentEvent else { return }
        let click: TrayClickRouter.Click
        switch event.type {
        case .rightMouseUp:
            click = .right
        case .leftMouseUp:
            click = event.modifierFlags.contains(.control) ? .leftWithControl : .left
        default:
            return
        }
        TrayClickRouter.route(
            click,
            onTogglePopover: { [weak self] in self?.togglePopover() },
            onToggleMute: { [weak self] in self?.appState.toggleMute() }
        )
    }

    private func setPopoverPinned(_ pinned: Bool) {
        if pinned {
            guard behaviorBeforePin == nil else { return }
            behaviorBeforePin = popover.behavior
            popover.behavior = .applicationDefined
        } else if let original = behaviorBeforePin {
            popover.behavior = original
            behaviorBeforePin = nil
        }
    }

    /// The popover only turns invisible while the cat is carried: closing it
    /// would end the drag, which belongs to its window.
    private func carryCatOut(to cursor: CGPoint) {
        popoverWindow?.alphaValue = 0
        overlay.carry(to: cursor)
    }

    private func dropCat() {
        overlay.drop()
        // No closing animation for a popover that is already invisible.
        popover.animates = false
        popover.close()
        popover.animates = true
        popoverWindow?.alphaValue = 1
    }

    private var popoverWindow: NSWindow? { popover.contentViewController?.view.window }

    private func togglePopover() {
        guard let button = statusItem?.button else { return }
        if popover.isShown {
            popover.performClose(nil)
        } else {
            appState.popoverWillOpen()
            // Activate so the popover takes focus instead of staying behind
            // the previously-active app.
            NSApp.activate(ignoringOtherApps: true)
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
            popoverWindow?.alphaValue = 1
        }
    }

    /// `withObservationTracking` is single-fire: re-subscribe inside
    /// `onChange` so we keep getting updates as long as the controller
    /// lives.
    private func observeStatus() {
        withObservationTracking { [weak self] in
            _ = self?.menuBarCat
            _ = self?.appState.muteWarning
        } onChange: {
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.updateButton()
                self.observeStatus()
            }
        }
    }

    private var menuBarCat: MenuBarCat {
        MenuBarCat(
            status: appState.status,
            hasMic: !appState.mics.isEmpty,
            amplitude: appState.smoothedAmplitude,
            reduceMotion: NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        )
    }

    /// Runs on every level update, so it only touches what changed.
    private func updateButton() {
        guard let button = statusItem?.button else { return }
        let cat = menuBarCat
        if cat != shownCat {
            shownCat = cat
            button.image = cat.image()
        }
        let state = appState.muteWarning ?? (cat.hasMic ? cat.status.label : "No microphone")
        let toolTip = "\(state) — left-click to open, right-click to toggle mute"
        if button.toolTip != toolTip { button.toolTip = toolTip }
    }
}

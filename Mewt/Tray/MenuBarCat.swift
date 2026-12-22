import AppKit

/// What the menu-bar icon shows. Same cat and same level as `VectorPoseView`
/// in the popover, but drawn as a template image: macOS colors the icon to
/// suit the menu bar, so the empty part is faint instead of a second color.
/// Equatable so the icon is only redrawn when it would look different.
struct MenuBarCat: Equatable {
    /// Menu-bar icon size. The canvas never changes, so neighbouring icons
    /// don't shift when the state does.
    static let size: CGFloat = 18
    private static let emptyAlpha: CGFloat = 0.35

    let status: MicStatus
    let hasMic: Bool
    /// In steps of half a point, one pixel on a Retina display.
    let fillHeight: CGFloat

    init(status: MicStatus, hasMic: Bool, amplitude: Double, reduceMotion: Bool) {
        self.status = status
        self.hasMic = hasMic
        let fill = hasMic ? CatMeter.fill(status: status, amplitude: amplitude, reduceMotion: reduceMotion) : 0
        fillHeight = (fill * Self.size * 2).rounded() / 2
    }

    func image() -> NSImage {
        let bounds = NSRect(x: 0, y: 0, width: Self.size, height: Self.size)
        let isPaw = hasMic && status == .muted
        let isWarning = hasMic && status == .partlyMuted
        let glyph = NSImage(named: isPaw ? "paw-print" : "cat")
        let badge = isWarning ? status.menuBarBadgeSymbol.flatMap { Self.badge($0) } : nil
        let fillHeight = fillHeight
        let image = NSImage(size: bounds.size, flipped: false) { _ in
            glyph?.draw(in: bounds, from: .zero, operation: .sourceOver, fraction: isPaw ? 1 : Self.emptyAlpha)
            if !isPaw {
                NSGraphicsContext.saveGraphicsState()
                NSRect(x: 0, y: 0, width: Self.size, height: fillHeight).clip()
                // Replaces the faint cat below the line instead of adding to it.
                glyph?.draw(in: bounds, from: .zero, operation: .copy, fraction: 1)
                NSGraphicsContext.restoreGraphicsState()
            }
            if let badge {
                let rect = NSRect(x: Self.size - badge.size.width - 0.5, y: 0.5, width: badge.size.width, height: badge.size.height)
                // Clear a hole so the badge doesn't merge with the cat.
                NSGraphicsContext.saveGraphicsState()
                NSGraphicsContext.current?.compositingOperation = .clear
                NSBezierPath(ovalIn: rect.insetBy(dx: -0.5, dy: -0.5)).fill()
                NSGraphicsContext.restoreGraphicsState()
                badge.draw(in: rect)
            }
            if isWarning {
                // Template images ignore color, so the warning is painted in.
                NSColor.systemOrange.set()
                bounds.fill(using: .sourceIn)
            }
            return true
        }
        image.isTemplate = !isWarning
        image.accessibilityDescription = hasMic ? status.label : "No microphone"
        return image
    }

    private static func badge(_ symbol: String) -> NSImage? {
        NSImage(systemSymbolName: symbol, accessibilityDescription: nil)?
            .withSymbolConfiguration(.init(pointSize: size * 0.55, weight: .bold))
    }
}

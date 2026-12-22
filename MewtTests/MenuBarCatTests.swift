import AppKit
import Testing
@testable import Mewt

@Suite("Menu-bar cat")
@MainActor
struct MenuBarCatTests {
    private func cat(_ status: MicStatus, hasMic: Bool = true, amplitude: Double = 0) -> MenuBarCat {
        MenuBarCat(status: status, hasMic: hasMic, amplitude: amplitude, reduceMotion: false)
    }

    /// Alpha down the middle of the icon, bottom to top, two samples a point.
    private func alphas(_ cat: MenuBarCat) throws -> [CGFloat] {
        let pixels = Int(MenuBarCat.size) * 2
        let rep = try #require(NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels, bitsPerSample: 8,
            samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
            bytesPerRow: 0, bitsPerPixel: 0
        ))
        rep.size = NSSize(width: MenuBarCat.size, height: MenuBarCat.size)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        cat.image().draw(in: NSRect(origin: .zero, size: rep.size))
        NSGraphicsContext.restoreGraphicsState()
        return (0..<pixels).map { rep.colorAt(x: pixels / 2, y: pixels - 1 - $0)?.alphaComponent ?? 0 }
    }

    @Test("Filled to the same level as the cat in the popover")
    func matchesPopover() throws {
        for amplitude in [0, 0.1, 0.24, 0.6] {
            let cat = cat(.talking, amplitude: amplitude)
            let expected = CatMeter.fill(status: .talking, amplitude: amplitude, reduceMotion: false) * MenuBarCat.size
            #expect(abs(cat.fillHeight - expected) <= 0.25)
            let column = try alphas(cat)
            let line = Int(cat.fillHeight * 2)
            #expect(column[line - 1] > 0.95)
            #expect(column[line + 1] > 0.2 && column[line + 1] < 0.5)
        }
    }

    @Test("No mic is an empty cat, whatever the state")
    func noMicIsEmpty() throws {
        for status in MicStatus.allCases {
            #expect(try alphas(cat(status, hasMic: false, amplitude: 1)).allSatisfy { $0 < 0.5 })
        }
    }

    @Test("Muted is the solid paw and ignores sound")
    func mutedIsPaw() throws {
        #expect(cat(.muted, amplitude: 1) == cat(.muted))
        #expect(try alphas(cat(.muted)) != alphas(cat(.unmuted)))
        #expect(try alphas(cat(.muted)).contains { $0 > 0.95 })
    }

    @Test("Only the warning brings its own color")
    func onlyWarningIsColored() {
        for status in MicStatus.allCases {
            #expect(cat(status).image().isTemplate == (status != .partlyMuted))
        }
        #expect(cat(.partlyMuted, hasMic: false).image().isTemplate)
    }

    @Test("Room noise doesn't redraw it")
    func noiseDoesNotRedraw() {
        #expect(cat(.unmuted, amplitude: 0.003) == cat(.unmuted, amplitude: 0.02))
    }
}

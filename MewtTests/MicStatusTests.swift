import Testing
@testable import Mewt

@Suite("MicStatus presentation")
struct MicStatusTests {
    @Test("Only the partly-muted warning composites a badge")
    func badgeOnlyForWarning() {
        #expect(MicStatus.partlyMuted.menuBarBadgeSymbol != nil)
        for status in MicStatus.allCases where status != .partlyMuted {
            #expect(status.menuBarBadgeSymbol == nil,
                    "unexpected badge for \(status): \(String(describing: status.menuBarBadgeSymbol))")
        }
    }

    @Test("Every case has a distinct emoji")
    func distinctEmoji() {
        let emojis = Set(MicStatus.allCases.map(\.emoji))
        #expect(emojis.count == MicStatus.allCases.count)
    }

    @Test("Every case has a non-empty label")
    func nonEmptyLabels() {
        for status in MicStatus.allCases {
            #expect(!status.label.isEmpty, "empty label for \(status)")
        }
    }

    @Test("talking has dedicated label and emoji — the rising fill carries the visual signal")
    func talkingPresentation() {
        #expect(MicStatus.talking.label == "Talking")
        #expect(MicStatus.talking.emoji == "😸")
        #expect(MicStatus.talking.menuBarBadgeSymbol == nil)
    }
}

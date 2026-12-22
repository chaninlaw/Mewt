import AppKit
import KeyboardShortcuts
import Testing
@testable import Mewt

@MainActor
@Suite("PopupSummary")
struct PopupSummaryTests {
    private static let builtIn = Mic(name: "Built-in", isDefault: false, isLive: false)
    private static let airPods = Mic(name: "AirPods", isDefault: true, isLive: false)
    private static let usbLive = Mic(name: "USB Mic", isDefault: false, isLive: true)

    private func make(
        _ status: MicStatus,
        _ mics: [Mic],
        permission: MicPermissionState = .granted,
        canReadLevel: Bool = true,
        muteFailure: String? = nil,
        talkShortcut: String? = "⌥Space"
    ) -> PopupSummary {
        PopupSummary(
            status: status, mics: mics, permission: permission,
            canReadLevel: canReadLevel, muteFailure: muteFailure, talkShortcut: talkShortcut
        )
    }

    @Test("Live mic names the default device", arguments: [MicStatus.unmuted, .talking])
    func live(status: MicStatus) {
        let summary = make(status, [Self.builtIn, Self.airPods])
        #expect(summary.tone == .live)
        #expect(summary.headline == "AirPods")
        #expect(summary.title == "Mic is on")
        #expect(summary.subtitle == "Apps can hear you")
        #expect(summary.action == .mute)
        #expect(summary.note == nil)
    }

    @Test("Muted text matches the number of mics")
    func mutedCounts() {
        #expect(make(.muted, [Self.airPods]).subtitle == "Your mic is muted")
        #expect(make(.muted, [Self.airPods, Self.builtIn]).subtitle == "Both mics muted")
        #expect(make(.muted, [Self.airPods, Self.builtIn, Self.builtIn]).subtitle == "All 3 mics muted")
        #expect(make(.muted, [Self.airPods]).note == .holdToTalk("⌥Space"))
    }

    @Test("No push-to-talk hint without a shortcut")
    func noShortcut() {
        #expect(make(.muted, [Self.airPods], talkShortcut: nil).note == nil)
    }

    @Test("A mic that stayed on is named, with a way out")
    func partlyMuted() {
        let summary = make(.partlyMuted, [Self.airPods, Self.builtIn, Self.usbLive])
        #expect(summary.tone == .warning)
        #expect(summary.headline == "1 of 3 mics still on")
        #expect(summary.subtitle == "USB Mic didn’t respond to mute")
        #expect(summary.action == .tryAgain)
        #expect(summary.note == .unmuteAll)
    }

    @Test("Push-to-talk disables the button")
    func pushToTalk() {
        let summary = make(.pushToTalk, [Self.airPods])
        #expect(summary.subtitle == "While you hold ⌥Space")
        #expect(!summary.isActionEnabled)
    }

    @Test("No mic wins over every status", arguments: MicStatus.allCases)
    func noMic(status: MicStatus) {
        let summary = make(status, [])
        #expect(summary.title == "No microphone")
        #expect(!summary.isActionEnabled)
    }

    @Test("Missing permission keeps the mute state and offers Allow", arguments: [MicStatus.unmuted, .muted])
    func noPermission(status: MicStatus) {
        let summary = make(status, [Self.airPods], permission: .denied, canReadLevel: false)
        #expect(summary.note == .allowLevel)
        #expect(summary.isActionEnabled)
        #expect(summary.title == (status == .muted ? "Mic is off" : "Mic is on"))
    }

    @Test("Problems replace the live subtitle")
    func problems() {
        #expect(make(.unmuted, [Self.airPods], canReadLevel: false).subtitle == "Can’t read the input level")
        #expect(make(.unmuted, [Self.airPods], muteFailure: "Nope").subtitle == "Nope")
    }
}

@Suite("CatMeter")
struct CatMeterTests {
    @Test("Rises with the voice and never overflows")
    func rises() {
        let levels = [0, 0.05, 0.2, 0.5, 1, 3].map {
            CatMeter.fill(status: .talking, amplitude: $0, reduceMotion: false)
        }
        #expect(levels == levels.sorted())
        #expect(levels.first == CatMeter.quiet)
        #expect(levels.last == 1)
    }

    @Test("A quiet live mic is still visibly on; muted is empty")
    func quietVersusMuted() {
        #expect(CatMeter.fill(status: .unmuted, amplitude: 0, reduceMotion: false) > 0.15)
        #expect(CatMeter.fill(status: .muted, amplitude: 1, reduceMotion: false) == 0)
    }

    @Test("Room noise doesn't move it; speech does")
    func ignoresRoomNoise() {
        let fill = { CatMeter.fill(status: .unmuted, amplitude: $0, reduceMotion: false) }
        #expect(fill(0.003) == CatMeter.quiet)
        #expect(fill(0.02) == CatMeter.quiet)
        #expect(fill(AmplitudeGate.defaultEnter) > CatMeter.quiet + 0.1)
    }

    @Test("Warning ignores the voice")
    func warningIsStill() {
        #expect(CatMeter.fill(status: .partlyMuted, amplitude: 0, reduceMotion: false)
            == CatMeter.fill(status: .partlyMuted, amplitude: 1, reduceMotion: false))
    }

    @Test("Reduce Motion has two levels")
    func reduceMotion() {
        let levels = Set([0, 0.02, 0.2, 0.6, 1].map {
            CatMeter.fill(status: .unmuted, amplitude: $0, reduceMotion: true)
        })
        #expect(levels == [CatMeter.quiet, CatMeter.steadyTalking])
    }
}

@MainActor
@Suite("Settings and Support")
struct SubPageTests {
    @Test("The same shortcut for both actions is ambiguous, none is not")
    func ambiguousShortcuts() {
        let key = KeyboardShortcuts.Shortcut(.m, modifiers: .option)
        #expect(ShortcutPair(toggleMute: key, pushToTalk: key).isAmbiguous)
        #expect(!ShortcutPair(toggleMute: key, pushToTalk: .init(.space, modifiers: .option)).isAmbiguous)
        #expect(!ShortcutPair(toggleMute: nil, pushToTalk: nil).isAmbiguous)
    }

    @Test("A bigger tip fills the cat more")
    func tipFill() {
        #expect((0..<3).map { SupportPage.fill(index: $0, count: 3) } == [0.4, 0.7, 1])
        #expect(SupportPage.fill(index: 0, count: 1) == 1)
        #expect(SupportPage.fill(index: nil, count: 0) == 0)
    }
}

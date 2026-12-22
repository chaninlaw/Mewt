import Foundation
import Testing
@testable import Mewt

@Suite("AppState integration")
@MainActor
struct AppStateTests {
    /// Each test gets its own UserDefaults suite so persisted properties
    /// (like `overlayVisible`) don't leak between tests or pick up state
    /// from the developer's `UserDefaults.standard`.
    private func makeState(
        defaults: UserDefaults? = nil
    ) -> (AppState, MockMuteController, MockAudioLevelMonitor, MockHotkeys, UserDefaults) {
        let mute = MockMuteController()
        let level = MockAudioLevelMonitor()
        let hotkeys = MockHotkeys()
        let suite = defaults ?? UserDefaults(suiteName: "AppStateTests.\(UUID().uuidString)")!
        let app = AppState(muteController: mute, levelMonitor: level, hotkeys: hotkeys, defaults: suite)
        return (app, mute, level, hotkeys, suite)
    }

    /// Fixed sleeps miss their moment when the main thread is busy.
    private func waitUntil(_ condition: () -> Bool) async throws {
        for _ in 0..<100 where !condition() {
            try await Task.sleep(for: .milliseconds(50))
        }
    }

    // MARK: - Toggle mute

    @Test("toggleMute calls mute() and updates isMuted/status")
    func toggleMutesController() {
        let (app, mute, _, _, _) = makeState()
        app.toggleMute()
        #expect(mute.muteCallCount == 1)
        #expect(app.isMuted == true)
        #expect(app.status == .muted)
    }

    @Test("Second toggle calls unmute()")
    func secondToggleUnmutes() {
        let (app, mute, _, _, _) = makeState()
        app.toggleMute()
        app.toggleMute()
        #expect(mute.muteCallCount == 1)
        #expect(mute.unmuteCallCount == 1)
        #expect(app.isMuted == false)
        #expect(app.status == .unmuted)
    }

    // MARK: - Mute failure path

    @Test("Mute failure reverts state and surfaces error message")
    func muteFailureReverts() {
        let (app, mute, _, _, _) = makeState()
        mute.muteShouldSucceed = false
        app.toggleMute()
        #expect(app.isMuted == false, "state machine reverted via .muteFailed")
        #expect(app.statusMessage == "Device doesn't support mute")
    }

    @Test("After mute failure, next toggle attempts mute again (not unmute)")
    func muteRetryAfterFailure() {
        let (app, mute, _, _, _) = makeState()
        mute.muteShouldSucceed = false
        app.toggleMute()
        #expect(mute.muteCallCount == 1)

        mute.muteShouldSucceed = true
        app.toggleMute()
        #expect(mute.muteCallCount == 2, "target was reverted, so next toggle is mute")
        #expect(app.isMuted == true)
    }

    @Test("One refusing mic warns by name and keeps the others muted")
    func partialMuteWarns() {
        let (app, mute, _, _, _) = makeState()
        mute.muteResults = [.stub(), .stub(.failed, name: "USB Mic")]
        app.toggleMute()
        #expect(app.status == .partlyMuted)
        #expect(app.muteWarning == "USB Mic is still on")
        #expect(app.isMuted == true, "intent is kept, so the next toggle unmutes")

        app.toggleMute()
        #expect(app.status == .unmuted)
        #expect(app.muteWarning == nil)
    }

    @Test("Several refusing mics are all named")
    func partialMuteNamesAll() {
        let (app, mute, _, _, _) = makeState()
        mute.muteResults = [.stub(), .stub(.failed, name: "USB Mic"), .stub(.failed, name: "Webcam")]
        app.toggleMute()
        #expect(app.muteWarning == "USB Mic and Webcam are still on")
    }

    @Test("retryMute asks again and clears the warning")
    func retryClearsWarning() {
        let (app, mute, _, _, _) = makeState()
        mute.muteResults = [.stub(), .stub(.failed, name: "USB Mic")]
        app.toggleMute()

        mute.muteResults = [.stub(), .stub(name: "USB Mic")]
        app.retryMute()
        #expect(mute.muteCallCount == 2)
        #expect(app.status == .muted)
    }

    @Test("A virtual device that can't mute only matters as the default input")
    func virtualDeviceWarnsOnlyAsDefault() {
        let (app, mute, _, _, _) = makeState()
        mute.muteResults = [.stub(), .stub(.failed, name: "BlackHole", isVirtual: true)]
        app.toggleMute()
        #expect(app.status == .muted)

        mute.muteResults = [.stub(), .stub(.failed, name: "BlackHole", isVirtual: true, isDefault: true)]
        mute.simulateDeviceChange()
        #expect(app.status == .partlyMuted)
    }

    @Test("Releasing push-to-talk onto a refusing mic warns instead of showing Muted")
    func pttReleaseFailureWarns() {
        let (app, mute, _, _, _) = makeState()
        app.toggleMute()
        app.pttDown()
        mute.muteShouldSucceed = false
        app.pttUp()
        #expect(app.status == .partlyMuted)
    }

    @Test("Plugging in a mic that refuses mute warns")
    func hotPlugFailureWarns() {
        let (app, mute, _, _, _) = makeState()
        app.toggleMute()
        mute.muteResults = [.stub(), .stub(.failed, name: "USB Mic")]
        mute.simulateDeviceChange()
        #expect(app.muteWarning == "USB Mic is still on")
    }

    @Test("No mic at all: toggling reports it and stays unmuted")
    func noMicReverts() {
        let (app, mute, _, _, _) = makeState()
        mute.muteResults = []
        app.toggleMute()
        #expect(app.isMuted == false)
        #expect(app.statusMessage == "No microphone detected")
    }

    @Test("A slow driver is checked again before warning")
    func pendingMuteIsVerified() async throws {
        let (app, mute, _, _, _) = makeState()
        mute.muteResults = [.stub(), .stub(.pending, name: "AirPods")]
        mute.verifyResults = [.stub(), .stub(.failed, name: "AirPods")]
        app.toggleMute()
        #expect(app.status == .muted, "no warning flash while the driver settles")

        try await Task.sleep(for: .seconds(1.2))
        #expect(mute.verifyCallCount == 1)
        #expect(app.muteWarning == "AirPods is still on")
    }

    @Test("Unmuting cancels a scheduled check")
    func unmuteCancelsVerification() async throws {
        let (app, mute, _, _, _) = makeState()
        mute.muteResults = [.stub(.pending)]
        app.toggleMute()
        app.toggleMute()
        // Unmuting itself reads the devices once, for the mic list.
        let readsAfterUnmute = mute.verifyCallCount
        try await Task.sleep(for: .seconds(1.2))
        #expect(mute.verifyCallCount == readsAfterUnmute)
        #expect(app.status == .unmuted)
    }

    // MARK: - Push-to-talk

    @Test("PTT during muted: unmutes on down, re-mutes on up")
    func pttRestoresMute() {
        let (app, mute, _, _, _) = makeState()
        app.toggleMute()
        #expect(mute.muteCallCount == 1)
        #expect(mute.unmuteCallCount == 0)

        app.pttDown()
        #expect(mute.unmuteCallCount == 1)
        #expect(app.pttActive == true)
        #expect(app.isMuted == false)
        #expect(app.status == .pushToTalk)

        app.pttUp()
        #expect(mute.muteCallCount == 2)
        #expect(app.pttActive == false)
        #expect(app.isMuted == true)
    }

    @Test("PTT from unmuted preserves unmuted state (Phase 1 invariant)")
    func pttFromUnmutedInvariant() {
        let (app, _, _, _, _) = makeState()
        app.pttDown()
        app.pttUp()
        #expect(app.isMuted == false)
    }

    @Test("Three pttDowns then one pttUp restores mute (re-entrance handling)")
    func multiplePttDownSinglePttUp() {
        let (app, _, _, _, _) = makeState()
        app.toggleMute()
        app.pttDown()
        app.pttDown()
        app.pttDown()
        #expect(app.pttActive == true)
        #expect(app.isMuted == false)

        app.pttUp()
        #expect(app.pttActive == false)
        #expect(app.isMuted == true, "single pttUp restores after multiple pttDowns")
    }

    // MARK: - Device change

    @Test("Device change while muted re-applies mute on new device")
    func deviceChangeReappliesMute() {
        let (app, mute, _, _, _) = makeState()
        app.toggleMute()
        #expect(mute.muteCallCount == 1)

        mute.simulateDeviceChange()
        #expect(mute.muteCallCount == 2, "new device must inherit mute intent")
        #expect(app.statusMessage == "Input device changed")
    }

    @Test("Device change while unmuted re-applies unmute")
    func deviceChangeReappliesUnmute() {
        // Hold the AppState — `wireCallbacks` uses [weak self], so
        // letting `app` drop here lets the callback no-op when
        // `simulateDeviceChange` fires (and `unmuteCallCount` stays 0).
        let (app, mute, _, _, _) = makeState()
        mute.simulateDeviceChange()
        #expect(mute.unmuteCallCount == 1)
        #expect(app.isMuted == false)
    }

    @Test("Device change with transient mute() failure does NOT revert mute intent")
    func deviceChangeKeepsMuteOnTransientFailure() {
        let (app, mute, _, _, _) = makeState()
        // First, user toggles mute successfully.
        app.toggleMute()
        #expect(app.isMuted == true)

        // Now simulate a device hot-plug where the device list briefly
        // empties out: `mute()` has nothing to report. The handler must NOT
        // call `.muteFailed` on the state machine here — that would
        // silently un-mute the user. The intent persists; the next
        // callback will re-apply when devices are back.
        mute.muteResults = []
        mute.simulateDeviceChange()
        #expect(app.isMuted == true, "mute intent must survive transient device-change failure")
        #expect(app.status == .muted)

        // When devices come back (`mute()` succeeds again), state stays muted.
        mute.muteShouldSucceed = true
        mute.simulateDeviceChange()
        #expect(app.isMuted == true)
    }

    // MARK: - Level monitor wiring

    @Test("Level updates propagate to inputLevel")
    func levelUpdatesPropagate() {
        let (app, _, level, _, _) = makeState()
        level.simulateLevel(0.42)
        #expect(app.inputLevel == 0.42)
    }

    @Test("A mic whose level can't be read is not reported as missing")
    func levelFailureIsNotMissingMic() async throws {
        let (app, mute, level, _, _) = makeState()
        level.startError = AudioLevelMonitorError.engineStartFailed(NSError(domain: "test", code: -10868))
        mute.simulateDeviceChange()
        try await waitUntil { app.levelMonitorFailed }
        #expect(app.levelMonitorFailed)
        #expect(app.statusMessage == "Mic listener unavailable")

        level.startError = nil
        try await waitUntil { app.inputAvailable }
        #expect(app.levelMonitorFailed == false)
        #expect(app.inputAvailable)
        #expect(app.statusMessage.isEmpty)
    }

    // MARK: - Talking state (amplitude gate while unmuted)

    @Test("Unmuted + amplitude above enter threshold → .talking")
    func talkingFiresWhileUnmuted() {
        let (app, _, level, _, _) = makeState()
        level.simulateLevel(0.5)
        #expect(app.isTalkingNow == true)
        #expect(app.status == .talking)
    }

    @Test("Quiet input keeps status at .unmuted (gate stays closed)")
    func quietStaysUnmuted() {
        let (app, _, level, _, _) = makeState()
        level.simulateLevel(0.02)
        #expect(app.isTalkingNow == false)
        #expect(app.status == .unmuted)
    }

    // Gate-level "drop below exit closes" is fully covered by
    // `AmplitudeGateTests.closesAtExit`. Re-running it through
    // `AppState.simulateLevel` would compose with `AmplitudeSmoother`'s
    // EMA, which only decays in real wall-clock time — non-deterministic
    // in synchronous tests without a clock-injection seam.

    @Test("PTT while unmuted is a visual no-op (talking continues to show)")
    func pttFromUnmutedDoesNotOverrideTalking() {
        let (app, _, level, _, _) = makeState()
        level.simulateLevel(0.5)
        #expect(app.status == .talking)
        // PTT here is functionally a no-op — mic was already open. The
        // mascot must NOT flash `.pushToTalk` on every keypress; it stays
        // in whatever the underlying state was.
        app.pttDown()
        #expect(app.status == .talking)
        app.pttUp()
        #expect(app.status == .talking)
    }

    @Test("PTT while unmuted + silent stays .unmuted (no spurious .pushToTalk)")
    func pttFromUnmutedSilentStaysUnmuted() {
        let (app, _, _, _, _) = makeState()
        #expect(app.status == .unmuted)
        app.pttDown()
        #expect(app.status == .unmuted, "PTT keypress alone must not change visible state when not muted")
        app.pttUp()
        #expect(app.status == .unmuted)
    }

    @Test("PTT while muted shows .pushToTalk (overrides muted)")
    func pttFromMutedShowsPushToTalk() {
        let (app, _, _, _, _) = makeState()
        app.toggleMute()
        #expect(app.status == .muted)
        app.pttDown()
        #expect(app.status == .pushToTalk)
    }

    // MARK: - Hotkey wiring

    @Test("Hotkey toggle event drives toggleMute()")
    func hotkeyToggleWired() {
        let (app, mute, _, hotkeys, _) = makeState()
        hotkeys.simulateToggle()
        #expect(mute.muteCallCount == 1)
        #expect(app.isMuted == true)
    }

    @Test("Hotkey PTT events drive pttActive transitions")
    func hotkeyPTTWired() {
        let (app, _, _, hotkeys, _) = makeState()
        app.toggleMute()
        hotkeys.simulatePTTDown()
        #expect(app.pttActive == true)
        hotkeys.simulatePTTUp()
        #expect(app.pttActive == false)
    }

    @Test("shutDown() unmutes, so the mic isn't left silent after exit")
    func shutDownUnmutes() {
        let (app, mute, level, _, _) = makeState()
        app.toggleMute()
        app.shutDown()
        #expect(mute.unmuteCallCount == 1)
        #expect(level.stopCallCount == 1)
    }

    // MARK: - start() env guard

    @Test("start() is no-op under XCTest host")
    func startGuardedUnderTest() {
        let (app, mute, level, hotkeys, _) = makeState()
        app.start()
        #expect(mute.startObservingCallCount == 0)
        #expect(level.startCallCount == 0)
        #expect(hotkeys.startCallCount == 0)
    }

    // MARK: - Status enum transitions

    @Test("Status walks through real events end-to-end")
    func statusTransitions() {
        let (app, _, level, _, _) = makeState()
        #expect(app.status == .unmuted)

        app.toggleMute()
        #expect(app.status == .muted)

        app.pttDown()
        #expect(app.status == .pushToTalk)

        app.pttUp()
        #expect(app.status == .muted, "back to muted after PTT released")

        app.toggleMute()
        level.simulateLevel(0.5)
        #expect(app.status == .talking)
        // Closing the gate by feeding 0.0 isn't deterministic here
        // because `AmplitudeSmoother`'s EMA decays on wall-clock time;
        // see `AmplitudeGateTests.closesAtExit` for that branch.
    }

    // MARK: - Phase 1 regression

    @Test("Phase 1 bug repro: toggle during PTT then release lands in correct state")
    func phase1Regression() {
        let (app, _, _, _, _) = makeState()
        app.toggleMute()       // muted
        app.pttDown()          // physical unmute
        app.toggleMute()       // target → unmute (during PTT)
        app.pttUp()            // physical reflects target = unmute
        #expect(app.isMuted == false)
        #expect(app.pttActive == false)
    }

    // MARK: - Overlay visibility persistence (Phase 3)

    @Test("The cat doesn't float until asked")
    func overlayDefaultsOff() {
        let (app, _, _, _, _) = makeState()
        #expect(app.overlayVisible == false)
    }

    @Test("Setting overlayVisible writes to UserDefaults")
    func overlayPersistsOnSet() {
        let (app, _, _, _, defaults) = makeState()
        app.overlayVisible = false
        #expect(defaults.object(forKey: "overlay.visible") as? Bool == false)
    }

    @Test("Persisted overlayVisible=false is restored on init")
    func overlayRestoredFromDefaults() {
        let suite = UserDefaults(suiteName: "AppStateTests.\(UUID().uuidString)")!
        suite.set(false, forKey: "overlay.visible")
        let (app, _, _, _, _) = makeState(defaults: suite)
        #expect(app.overlayVisible == false)
    }

    @Test("Persisted overlayVisible=true round-trips")
    func overlayRoundTripTrue() {
        let suite = UserDefaults(suiteName: "AppStateTests.\(UUID().uuidString)")!
        let (first, _, _, _, _) = makeState(defaults: suite)
        first.overlayVisible = false
        first.overlayVisible = true
        let (second, _, _, _, _) = makeState(defaults: suite)
        #expect(second.overlayVisible == true)
    }

    // MARK: - Mic list

    @Test("Mic list follows mute and unmute, without irrelevant virtual devices")
    func micList() {
        let (app, mute, _, _, _) = makeState()
        let virtual = MicMuteResult.stub(.failed, name: "Aggregate", isVirtual: true)
        mute.verifyResults = [.stub(.failed, name: "AirPods", isDefault: true), virtual]
        mute.muteResults = [.stub(.muted, name: "AirPods", isDefault: true), virtual]

        app.refreshLiveMics()
        #expect(app.mics == [Mic(name: "AirPods", isDefault: true, isLive: true)])
        app.toggleMute()
        #expect(app.mics == [Mic(name: "AirPods", isDefault: true, isLive: false)])
        #expect(app.status == .muted)
        app.toggleMute()
        #expect(app.mics == [Mic(name: "AirPods", isDefault: true, isLive: true)])
        #expect(app.liveMics.isEmpty)
    }

    @Test("A refresh while muted doesn't mark mics as live")
    func refreshWhileMuted() {
        let (app, _, _, _, _) = makeState()
        app.toggleMute()
        app.refreshLiveMics()
        #expect(app.status == .muted)
    }
}

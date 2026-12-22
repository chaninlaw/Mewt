import Foundation
@testable import Mewt

@MainActor
final class MockMuteController: MicMuteControlling {
    var onDefaultDeviceChanged: (() -> Void)?

    private(set) var muteCallCount = 0
    private(set) var unmuteCallCount = 0
    private(set) var startObservingCallCount = 0
    private(set) var verifyCallCount = 0
    /// What `mute()` reports.
    var muteResults: [MicMuteResult] = [.stub()]
    /// What `verifyMute()` reports.
    var verifyResults: [MicMuteResult] = [.stub()]
    /// Shorthand for one ordinary mic that either mutes or refuses.
    var muteShouldSucceed: Bool {
        get { muteResults.contains { $0.outcome != .failed } }
        set { muteResults = [.stub(newValue ? .muted : .failed)] }
    }
    var transport: DefaultInputTransport = .wired

    func mute() -> [MicMuteResult] {
        muteCallCount += 1
        return muteResults
    }

    func verifyMute() -> [MicMuteResult] {
        verifyCallCount += 1
        return verifyResults
    }

    func recoverFromUncleanExit() {}

    @discardableResult
    func unmute() -> Bool {
        unmuteCallCount += 1
        return true
    }

    func startObservingDeviceChange() {
        startObservingCallCount += 1
    }

    func defaultInputTransport() -> DefaultInputTransport {
        transport
    }

    func simulateDeviceChange() {
        onDefaultDeviceChanged?()
    }
}

extension MicMuteResult {
    static func stub(
        _ outcome: Outcome = .muted, name: String = "Built-in", isVirtual: Bool = false, isDefault: Bool = false
    ) -> MicMuteResult {
        MicMuteResult(name: name, isVirtual: isVirtual, isDefault: isDefault, outcome: outcome)
    }
}

@MainActor
final class MockAudioLevelMonitor: AudioLevelMonitoring {
    var onLevelUpdate: ((Float) -> Void)?

    private(set) var startCallCount = 0
    private(set) var stopCallCount = 0
    var startError: (any Error)?

    func start() throws {
        startCallCount += 1
        if let startError { throw startError }
    }

    func stop() {
        stopCallCount += 1
    }

    func simulateLevel(_ level: Float) {
        onLevelUpdate?(level)
    }
}

@MainActor
final class MockHotkeys: HotkeyProviding {
    var onToggle: (() -> Void)?
    var onPTTDown: (() -> Void)?
    var onPTTUp: (() -> Void)?

    private(set) var startCallCount = 0

    func start() {
        startCallCount += 1
    }

    func simulateToggle() { onToggle?() }
    func simulatePTTDown() { onPTTDown?() }
    func simulatePTTUp() { onPTTUp?() }
}

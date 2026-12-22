import CoreAudio
import Foundation
import Testing
@testable import Mewt

@MainActor
private final class FakeHAL: InputDeviceHAL {
    struct Device {
        var name = "Mic"
        var transport = kAudioDeviceTransportTypeUSB
        var channels: UInt32 = 1
        /// Element → value. A missing element has no such control.
        var mutes: [UInt32: Bool] = [:]
        var volumes: [UInt32: Float] = [:]
        /// The driver says yes but nothing changes.
        var ignoresMuteWrites = false
        var ignoresVolumeWrites = false
    }

    var devices: [AudioDeviceID: Device] = [:]
    var defaultID: AudioDeviceID?

    func inputDeviceIDs() -> [AudioDeviceID] { devices.keys.sorted() }
    func defaultInputDeviceID() -> AudioDeviceID? { defaultID }
    func uid(_ device: AudioDeviceID) -> String? { devices[device].map { "uid-\($0.name)" } }
    func name(_ device: AudioDeviceID) -> String? { devices[device]?.name }
    func transportType(_ device: AudioDeviceID) -> UInt32 { devices[device]!.transport }
    func channelCount(_ device: AudioDeviceID) -> UInt32 { devices[device]!.channels }
    func isMuted(_ device: AudioDeviceID, element: UInt32) -> Bool? { devices[device]!.mutes[element] }
    func volume(_ device: AudioDeviceID, element: UInt32) -> Float? { devices[device]!.volumes[element] }

    func setMuted(_ device: AudioDeviceID, element: UInt32, _ muted: Bool) -> Bool {
        guard devices[device]!.mutes[element] != nil else { return false }
        if !devices[device]!.ignoresMuteWrites { devices[device]!.mutes[element] = muted }
        return true
    }

    func setVolume(_ device: AudioDeviceID, element: UInt32, _ volume: Float) -> Bool {
        guard devices[device]!.volumes[element] != nil else { return false }
        if !devices[device]!.ignoresVolumeWrites { devices[device]!.volumes[element] = volume }
        return true
    }
}

@Suite("InputDeviceMuter policy")
@MainActor
struct InputDeviceMuterTests {
    private let hal = FakeHAL()
    private let defaults = UserDefaults(suiteName: "InputDeviceMuterTests.\(UUID().uuidString)")!
    private var muter: InputDeviceMuter { InputDeviceMuter(hal: hal, defaults: defaults) }

    @Test("Uses both mute and volume, then puts the volume back")
    func mutesBothWaysAndRestores() {
        hal.devices[1] = .init(mutes: [0: false], volumes: [0: 0.7])
        #expect(muter.mute().map(\.outcome) == [.muted])
        #expect(hal.devices[1]!.mutes[0] == true)
        #expect(hal.devices[1]!.volumes[0] == 0)

        muter.unmute()
        #expect(hal.devices[1]!.mutes[0] == false)
        #expect(hal.devices[1]!.volumes[0] == 0.7)
        #expect(muter.hasUnrestoredVolumes == false)
    }

    @Test("A mic with only a volume control is silenced by volume")
    func volumeOnly() {
        hal.devices[1] = .init(volumes: [0: 0.5])
        #expect(muter.mute().map(\.outcome) == [.muted])
    }

    @Test("One muted channel out of two is not muted")
    func oneChannelIsNotEnough() {
        hal.devices[1] = .init(channels: 2, mutes: [1: false])
        #expect(muter.mute().map(\.outcome) == [.pending])
        #expect(muter.currentResults(ifLive: .failed).map(\.outcome) == [.failed])
    }

    @Test("All channels muted counts without a main control")
    func allChannels() {
        hal.devices[1] = .init(channels: 2, mutes: [1: false], volumes: [2: 0.4])
        #expect(muter.mute().map(\.outcome) == [.muted])
    }

    @Test("Bluetooth at volume 0 without mute is still live")
    func bluetoothVolumeIsNotSilence() {
        hal.devices[1] = .init(transport: kAudioDeviceTransportTypeBluetooth, volumes: [0: 0.5])
        #expect(muter.mute().map(\.outcome) == [.failed])
    }

    @Test("A driver that accepts mute but doesn't apply it is pending, not muted")
    func acceptedButNotApplied() {
        hal.devices[1] = .init(mutes: [0: false], ignoresMuteWrites: true)
        #expect(muter.mute().map(\.outcome) == [.pending])
    }

    @Test("Each device is reported on its own")
    func perDeviceResults() {
        hal.devices[1] = .init(name: "Built-in", mutes: [0: false])
        hal.devices[2] = .init(name: "USB Mic")
        hal.devices[3] = .init(name: "BlackHole", transport: kAudioDeviceTransportTypeVirtual)
        hal.defaultID = 3
        #expect(muter.mute() == [
            .stub(name: "Built-in"),
            .stub(.failed, name: "USB Mic"),
            .stub(.failed, name: "BlackHole", isVirtual: true, isDefault: true),
        ])
    }

    @Test("Muting twice keeps the user's volume, not our zero")
    func doubleMuteKeepsVolume() {
        hal.devices[1] = .init(mutes: [0: false], volumes: [0: 0.6])
        _ = muter.mute()
        _ = muter.mute()
        muter.unmute()
        #expect(hal.devices[1]!.volumes[0] == 0.6)
    }

    @Test("Per-channel balance survives")
    func channelBalance() {
        hal.devices[1] = .init(channels: 2, mutes: [0: false], volumes: [1: 0.25, 2: 0.75])
        _ = muter.mute()
        muter.unmute()
        #expect(hal.devices[1]!.volumes == [1: 0.25, 2: 0.75])
    }

    @Test("A new process restores volumes after a crash, even under a new device ID")
    func restoresAfterCrash() {
        hal.devices[1] = .init(mutes: [0: false], volumes: [0: 0.8])
        _ = muter.mute()

        hal.devices[9] = hal.devices.removeValue(forKey: 1)
        let relaunched = InputDeviceMuter(hal: hal, defaults: defaults)
        #expect(relaunched.hasUnrestoredVolumes)
        relaunched.unmute()
        #expect(hal.devices[9]!.volumes[0] == 0.8)
        #expect(hal.devices[9]!.mutes[0] == false)
    }

    @Test("A mic unplugged while muted gets its volume back when it returns")
    func restoresAfterReplug() {
        hal.devices[1] = .init(mutes: [0: false], volumes: [0: 0.8])
        _ = muter.mute()
        let unplugged = hal.devices.removeValue(forKey: 1)
        muter.unmute()
        #expect(muter.hasUnrestoredVolumes)

        hal.devices[2] = unplugged
        muter.unmute()
        #expect(hal.devices[2]!.volumes[0] == 0.8)
    }

    @Test("A mic already at volume 0 is left there")
    func userZeroIsKept() {
        hal.devices[1] = .init(mutes: [0: false], volumes: [0: 0])
        _ = muter.mute()
        muter.unmute()
        #expect(hal.devices[1]!.volumes[0] == 0)
    }
}

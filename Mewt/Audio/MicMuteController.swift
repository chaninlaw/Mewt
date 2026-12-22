import CoreAudio
import Foundation
import os

@MainActor
protocol MicMuteControlling: AnyObject {
    var onDefaultDeviceChanged: (() -> Void)? { get set }
    /// Mutes every connected input device and reports each one.
    func mute() -> [MicMuteResult]
    /// Reads the devices again without changing them. Devices that are
    /// still live come back as `.failed`.
    func verifyMute() -> [MicMuteResult]
    @discardableResult func unmute() -> Bool
    /// Undoes a mute left behind by a run that ended without unmuting.
    func recoverFromUncleanExit()
    func startObservingDeviceChange()
    /// Snapshot of the current default input device's transport type.
    /// Included in bug reports.
    func defaultInputTransport() -> DefaultInputTransport
}

/// Classification of the current default input device.
enum DefaultInputTransport: Equatable {
    /// Built-in mic, USB / Thunderbolt interface, anything that is not
    /// Bluetooth.
    case wired

    /// Bluetooth (AirPods, Bluetooth headset).
    case bluetooth(deviceName: String?)

    /// No default input device connected.
    case absent
}

final class MicMuteController: MicMuteControlling {
    private let log = Logger(subsystem: "com.chaninlaw.Mewt", category: "MicMute")
    private let hal: any InputDeviceHAL
    private let muter: InputDeviceMuter
    private var isObservingDefault = false
    private var isObservingDevices = false

    /// Fires when the default input device changes OR the device topology changes
    /// (hot-plug, AirPods connect/disconnect, etc.). Consumer should re-apply intended
    /// mute state — the set of muted devices may have shifted.
    var onDefaultDeviceChanged: (() -> Void)?

    convenience init() {
        self.init(hal: CoreAudioHAL(), defaults: .standard)
    }

    init(hal: any InputDeviceHAL, defaults: UserDefaults) {
        self.hal = hal
        self.muter = InputDeviceMuter(hal: hal, defaults: defaults)
    }

    deinit {
        if isObservingDefault {
            var a = Self.defaultInputDeviceAddress
            AudioObjectRemovePropertyListener(
                AudioObjectID(kAudioObjectSystemObject), &a,
                Self.topologyListener,
                Unmanaged.passUnretained(self).toOpaque()
            )
        }
        if isObservingDevices {
            var a = Self.devicesAddress
            AudioObjectRemovePropertyListener(
                AudioObjectID(kAudioObjectSystemObject), &a,
                Self.topologyListener,
                Unmanaged.passUnretained(self).toOpaque()
            )
        }
    }

    // MARK: - Public API

    /// Mute every connected input device. Apps that pinned to a specific device
    /// (e.g. Chrome/WebRTC that doesn't hot-migrate on default-device change) are
    /// silenced regardless of which device they're reading from.
    func mute() -> [MicMuteResult] {
        let results = muter.mute()
        logResults("mute", results)
        return results
    }

    func verifyMute() -> [MicMuteResult] {
        let results = muter.currentResults(ifLive: .failed)
        logResults("verify", results)
        return results
    }

    @discardableResult
    func unmute() -> Bool {
        let anySuccess = muter.unmute()
        log.info("unmute anySuccess=\(anySuccess)")
        return anySuccess
    }

    func recoverFromUncleanExit() {
        guard muter.hasUnrestoredVolumes else { return }
        log.notice("restoring mic volumes left at zero by a previous run")
        muter.unmute()
    }

    private func logResults(_ action: String, _ results: [MicMuteResult]) {
        for result in results {
            log.info("\(action, privacy: .public) \(result.name, privacy: .private(mask: .hash)) virtual=\(result.isVirtual) default=\(result.isDefault): \(String(describing: result.outcome), privacy: .public)")
        }
    }

    func defaultInputTransport() -> DefaultInputTransport {
        guard let device = hal.defaultInputDeviceID() else { return .absent }
        switch hal.transportType(device) {
        case kAudioDeviceTransportTypeBluetooth, kAudioDeviceTransportTypeBluetoothLE:
            return .bluetooth(deviceName: hal.name(device))
        default:
            return .wired
        }
    }

    func startObservingDeviceChange() {
        if !isObservingDefault {
            var a = Self.defaultInputDeviceAddress
            let status = AudioObjectAddPropertyListener(
                AudioObjectID(kAudioObjectSystemObject), &a,
                Self.topologyListener,
                Unmanaged.passUnretained(self).toOpaque()
            )
            if status == noErr { isObservingDefault = true }
            else { log.error("default-device listener install failed: \(status)") }
        }
        if !isObservingDevices {
            var a = Self.devicesAddress
            let status = AudioObjectAddPropertyListener(
                AudioObjectID(kAudioObjectSystemObject), &a,
                Self.topologyListener,
                Unmanaged.passUnretained(self).toOpaque()
            )
            if status == noErr { isObservingDevices = true }
            else { log.error("devices-list listener install failed: \(status)") }
        }
    }

    // MARK: - Topology listener

    nonisolated private static let defaultInputDeviceAddress = AudioObjectPropertyAddress(
        mSelector: kAudioHardwarePropertyDefaultInputDevice,
        mScope: kAudioObjectPropertyScopeGlobal,
        mElement: kAudioObjectPropertyElementMain
    )

    nonisolated private static let devicesAddress = AudioObjectPropertyAddress(
        mSelector: kAudioHardwarePropertyDevices,
        mScope: kAudioObjectPropertyScopeGlobal,
        mElement: kAudioObjectPropertyElementMain
    )

    nonisolated(unsafe) private static let topologyListener: AudioObjectPropertyListenerProc = {
        _, _, _, clientData in
        guard let clientData else { return noErr }
        let controller = Unmanaged<MicMuteController>.fromOpaque(clientData).takeUnretainedValue()
        DispatchQueue.main.async {
            controller.onDefaultDeviceChanged?()
        }
        return noErr
    }
}

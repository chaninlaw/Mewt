import CoreAudio
import Foundation

/// What happened to one input device after a mute request.
struct MicMuteResult: Equatable {
    enum Outcome: Equatable {
        /// Read back from CoreAudio as silent.
        case muted
        /// The device accepted the request but still reads as live. Some
        /// drivers apply property changes asynchronously, so this is only
        /// a failure if it persists.
        case pending
        /// The device refused every way of silencing it.
        case failed
    }

    let name: String
    /// Virtual and aggregate devices carry audio from other devices, and
    /// many expose no mute control.
    let isVirtual: Bool
    let isDefault: Bool
    var outcome: Outcome

    /// Whether this device leaving mute off is worth telling the user. A
    /// virtual device only matters when it is the one apps record from.
    var isRelevant: Bool { !isVirtual || isDefault }
}

/// The CoreAudio calls muting needs, one device property at a time, so the
/// policy in `InputDeviceMuter` is testable without hardware.
@MainActor
protocol InputDeviceHAL: AnyObject {
    func inputDeviceIDs() -> [AudioDeviceID]
    func defaultInputDeviceID() -> AudioDeviceID?
    /// Stable across reconnects and relaunches, unlike `AudioDeviceID`.
    func uid(_ device: AudioDeviceID) -> String?
    func name(_ device: AudioDeviceID) -> String?
    func transportType(_ device: AudioDeviceID) -> UInt32
    func channelCount(_ device: AudioDeviceID) -> UInt32
    /// `nil` when the element has no mute control.
    func isMuted(_ device: AudioDeviceID, element: AudioObjectPropertyElement) -> Bool?
    func setMuted(_ device: AudioDeviceID, element: AudioObjectPropertyElement, _ muted: Bool) -> Bool
    /// `nil` when the element has no volume control.
    func volume(_ device: AudioDeviceID, element: AudioObjectPropertyElement) -> Float?
    func setVolume(_ device: AudioDeviceID, element: AudioObjectPropertyElement, _ volume: Float) -> Bool
}

/// Silences and restores every connected input device, and reports what each
/// device actually did.
///
/// Every device gets both `kAudioDevicePropertyMute = 1` and volume 0, on the
/// main element and every channel: some USB drivers ignore the mute property,
/// and Bluetooth (HFP) drivers ignore volume.
///
/// Volumes are written to `defaults` before they are zeroed. CoreAudio keeps
/// a device's volume after we exit, so a crash while muted would otherwise
/// leave the user's mic silent for good.
@MainActor
final class InputDeviceMuter {
    private let hal: any InputDeviceHAL
    private let defaults: UserDefaults

    static let savedVolumesKey = "mute.savedVolumes"
    /// Volumes at or below this count as silent.
    private static let silentVolume: Float = 0.001

    init(hal: any InputDeviceHAL, defaults: UserDefaults) {
        self.hal = hal
        self.defaults = defaults
    }

    func mute() -> [MicMuteResult] {
        hal.inputDeviceIDs().map { device in
            let elements = elements(of: device)
            var accepted = false
            for element in elements where hal.setMuted(device, element: element, true) {
                accepted = true
            }
            // Without a UID the volume could not be restored after a
            // relaunch, so leave it alone.
            if let uid = hal.uid(device) {
                saveVolumes(of: device, uid: uid, elements: elements)
                for element in elements where hal.setVolume(device, element: element, 0) {
                    // Volume alone never silences Bluetooth.
                    if !isBluetooth(device) { accepted = true }
                }
            }
            return result(for: device, ifLive: accepted ? .pending : .failed)
        }
    }

    /// Reads every device again without changing anything. Whatever is still
    /// live is reported as `ifLive`.
    func currentResults(ifLive: MicMuteResult.Outcome) -> [MicMuteResult] {
        hal.inputDeviceIDs().map { result(for: $0, ifLive: ifLive) }
    }

    @discardableResult
    func unmute() -> Bool {
        var anySuccess = false
        for device in hal.inputDeviceIDs() {
            let elements = elements(of: device)
            for element in elements where hal.setMuted(device, element: element, false) {
                anySuccess = true
            }
            if restoreVolumes(of: device, elements: elements) { anySuccess = true }
        }
        return anySuccess
    }

    /// True when a previous run ended without unmuting.
    var hasUnrestoredVolumes: Bool { !savedVolumes.isEmpty }

    // MARK: - Verification

    private func result(for device: AudioDeviceID, ifLive: MicMuteResult.Outcome) -> MicMuteResult {
        MicMuteResult(
            name: hal.name(device) ?? "Unknown microphone",
            isVirtual: isVirtual(device),
            isDefault: hal.defaultInputDeviceID() == device,
            outcome: isSilent(device) ? .muted : ifLive
        )
    }

    /// The main element covers the whole device; otherwise every channel has
    /// to be silent on its own.
    private func isSilent(_ device: AudioDeviceID) -> Bool {
        if isSilent(device, element: kAudioObjectPropertyElementMain) { return true }
        let channels = elements(of: device).dropFirst()
        return !channels.isEmpty && channels.allSatisfy { isSilent(device, element: $0) }
    }

    private func isSilent(_ device: AudioDeviceID, element: AudioObjectPropertyElement) -> Bool {
        if hal.isMuted(device, element: element) == true { return true }
        guard !isBluetooth(device), let volume = hal.volume(device, element: element) else { return false }
        return volume <= Self.silentVolume
    }

    // MARK: - Saved volumes

    /// Device UID → element → volume. Keys are strings to stay a valid
    /// property list.
    private var savedVolumes: [String: [String: Double]] {
        get { defaults.dictionary(forKey: Self.savedVolumesKey) as? [String: [String: Double]] ?? [:] }
        set {
            if newValue.isEmpty {
                defaults.removeObject(forKey: Self.savedVolumesKey)
            } else {
                defaults.set(newValue, forKey: Self.savedVolumesKey)
            }
        }
    }

    private func saveVolumes(of device: AudioDeviceID, uid: String, elements: [AudioObjectPropertyElement]) {
        // Already saved means already zeroed by us: the current values are
        // not the user's.
        guard savedVolumes[uid] == nil else { return }
        var volumes: [String: Double] = [:]
        for element in elements {
            if let volume = hal.volume(device, element: element) {
                volumes[String(element)] = Double(volume)
            }
        }
        guard volumes.values.contains(where: { $0 > Double(Self.silentVolume) }) else { return }
        savedVolumes[uid] = volumes
    }

    private func restoreVolumes(of device: AudioDeviceID, elements: [AudioObjectPropertyElement]) -> Bool {
        guard let uid = hal.uid(device), let volumes = savedVolumes[uid] else { return false }
        var restored = false
        // Main first: on some devices it moves the channels, which then get
        // their own values back.
        for element in elements {
            guard let volume = volumes[String(element)] else { continue }
            if hal.setVolume(device, element: element, Float(volume)) { restored = true }
        }
        // Keep the entry if the device refused, so the next unmute retries.
        if restored { savedVolumes[uid] = nil }
        return restored
    }

    // MARK: - Device traits

    private func elements(of device: AudioDeviceID) -> [AudioObjectPropertyElement] {
        [kAudioObjectPropertyElementMain] + (0..<hal.channelCount(device)).map { $0 + 1 }
    }

    private func isBluetooth(_ device: AudioDeviceID) -> Bool {
        [kAudioDeviceTransportTypeBluetooth, kAudioDeviceTransportTypeBluetoothLE]
            .contains(hal.transportType(device))
    }

    private func isVirtual(_ device: AudioDeviceID) -> Bool {
        [kAudioDeviceTransportTypeVirtual, kAudioDeviceTransportTypeAggregate, kAudioDeviceTransportTypeAutoAggregate]
            .contains(hal.transportType(device))
    }
}

import CoreAudio
import Foundation
import os

/// `InputDeviceHAL` backed by the real CoreAudio hardware layer.
@MainActor
final class CoreAudioHAL: InputDeviceHAL {
    private let log = Logger(subsystem: "com.chaninlaw.Mewt", category: "MicMute")

    func inputDeviceIDs() -> [AudioDeviceID] {
        let system = AudioObjectID(kAudioObjectSystemObject)
        var address = Self.address(kAudioHardwarePropertyDevices)
        var size: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(system, &address, 0, nil, &size) == noErr, size > 0 else { return [] }
        var ids = [AudioDeviceID](repeating: 0, count: Int(size) / MemoryLayout<AudioDeviceID>.size)
        guard AudioObjectGetPropertyData(system, &address, 0, nil, &size, &ids) == noErr else { return [] }
        return ids.filter { channelCount($0) > 0 }
    }

    func defaultInputDeviceID() -> AudioDeviceID? {
        let id: AudioDeviceID? = read(
            AudioObjectID(kAudioObjectSystemObject), Self.address(kAudioHardwarePropertyDefaultInputDevice), 0
        )
        return id == 0 ? nil : id
    }

    func uid(_ device: AudioDeviceID) -> String? { string(device, kAudioDevicePropertyDeviceUID) }
    func name(_ device: AudioDeviceID) -> String? { string(device, kAudioObjectPropertyName) }

    func transportType(_ device: AudioDeviceID) -> UInt32 {
        read(device, Self.address(kAudioDevicePropertyTransportType), 0) ?? kAudioDeviceTransportTypeUnknown
    }

    func channelCount(_ device: AudioDeviceID) -> UInt32 {
        var address = Self.inputAddress(kAudioDevicePropertyStreamConfiguration, kAudioObjectPropertyElementMain)
        var size: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(device, &address, 0, nil, &size) == noErr, size > 0 else { return 0 }
        let raw = UnsafeMutableRawPointer.allocate(
            byteCount: Int(size), alignment: MemoryLayout<AudioBufferList>.alignment
        )
        defer { raw.deallocate() }
        guard AudioObjectGetPropertyData(device, &address, 0, nil, &size, raw) == noErr else { return 0 }
        let buffers = UnsafeMutableAudioBufferListPointer(raw.assumingMemoryBound(to: AudioBufferList.self))
        return buffers.reduce(0) { $0 + $1.mNumberChannels }
    }

    func isMuted(_ device: AudioDeviceID, element: AudioObjectPropertyElement) -> Bool? {
        let value: UInt32? = read(device, Self.inputAddress(kAudioDevicePropertyMute, element), 0)
        return value.map { $0 != 0 }
    }

    func setMuted(_ device: AudioDeviceID, element: AudioObjectPropertyElement, _ muted: Bool) -> Bool {
        write(device, Self.inputAddress(kAudioDevicePropertyMute, element), UInt32(muted ? 1 : 0))
    }

    func volume(_ device: AudioDeviceID, element: AudioObjectPropertyElement) -> Float? {
        read(device, Self.inputAddress(kAudioDevicePropertyVolumeScalar, element), Float(0))
    }

    func setVolume(_ device: AudioDeviceID, element: AudioObjectPropertyElement, _ volume: Float) -> Bool {
        write(device, Self.inputAddress(kAudioDevicePropertyVolumeScalar, element), max(0, min(1, volume)))
    }

    // MARK: - Property access

    private static func address(_ selector: AudioObjectPropertySelector) -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(
            mSelector: selector,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
    }

    private static func inputAddress(
        _ selector: AudioObjectPropertySelector, _ element: AudioObjectPropertyElement
    ) -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(mSelector: selector, mScope: kAudioDevicePropertyScopeInput, mElement: element)
    }

    private func read<T: BitwiseCopyable>(
        _ object: AudioObjectID, _ address: AudioObjectPropertyAddress, _ initial: T
    ) -> T? {
        var address = address
        guard AudioObjectHasProperty(object, &address) else { return nil }
        var value = initial
        var size = UInt32(MemoryLayout<T>.size)
        return AudioObjectGetPropertyData(object, &address, 0, nil, &size, &value) == noErr ? value : nil
    }

    private func write<T: BitwiseCopyable>(
        _ object: AudioObjectID, _ address: AudioObjectPropertyAddress, _ value: T
    ) -> Bool {
        var address = address
        guard AudioObjectHasProperty(object, &address) else { return false }
        var settable: DarwinBoolean = false
        guard AudioObjectIsPropertySettable(object, &address, &settable) == noErr, settable.boolValue else { return false }
        var value = value
        let status = AudioObjectSetPropertyData(object, &address, 0, nil, UInt32(MemoryLayout<T>.size), &value)
        if status != noErr {
            // Surface the OSStatus so a bug report has something to grep for
            // in Console.
            log.error("set failed selector=\(address.mSelector, privacy: .public) device=\(object, privacy: .public) element=\(address.mElement, privacy: .public) status=\(status, privacy: .public)")
        }
        return status == noErr
    }

    private func string(_ object: AudioObjectID, _ selector: AudioObjectPropertySelector) -> String? {
        // CoreAudio writes a +1-retained CFString into the out-param;
        // `takeRetainedValue` balances it.
        var address = Self.address(selector)
        var size = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
        var value: Unmanaged<CFString>?
        guard AudioObjectGetPropertyData(object, &address, 0, nil, &size, &value) == noErr else { return nil }
        return value?.takeRetainedValue() as String?
    }
}

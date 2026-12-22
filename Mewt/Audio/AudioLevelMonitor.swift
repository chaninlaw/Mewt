import AVFoundation
import Foundation
import os

@MainActor
protocol AudioLevelMonitoring: AnyObject {
    var onLevelUpdate: ((Float) -> Void)? { get set }
    func start() throws
    func stop()
}

enum AudioLevelMonitorError: Error {
    /// No default input device is currently connected. Talk-while-muted
    /// detection requires a mic; the rest of Mewt (mute, hotkeys,
    /// overlay) still works without the level tap.
    case noInputDevice

    /// The user has not granted the app microphone permission, or has
    /// explicitly denied it. Surfaced separately so the UI can prompt
    /// the user to grant access in System Settings instead of showing a
    /// generic failure.
    case permissionDenied

    /// `AVAudioEngine.start()` failed for some other reason (resource
    /// busy, format mismatch on the rebound, audio service crashed).
    /// Wraps the underlying error so the caller can log it without
    /// having to reinterpret the failure.
    case engineStartFailed(any Error)
}

/// Taps the system input node to measure RMS amplitude. Drives the
/// mascot's amplitude-based reactions (`isTalkingNow` gate, smoothed
/// amplitude for variable-fps animation).
///
/// **Lifecycle:** one `AVAudioEngine` instance is reused across `stop()` /
/// `start()`. We *don't* recreate a working engine because
/// the audio I/O thread on the previous engine can still be processing
/// a buffer when the new engine starts, which produced an
/// `EXC_BAD_ACCESS` on Thread 13 the moment the user switched default
/// inputs in System Settings. Format changes are handled by
/// subscribing to `AVAudioEngine.configurationChangeNotification` and
/// reinstalling the tap there — Apple's recommended pattern.
///
/// The one exception is an engine that failed to start: it has no I/O
/// thread to race with, and it can hold a stale format forever (see
/// `replaceEngine()`).
final class AudioLevelMonitor: AudioLevelMonitoring {
    private let log = Logger(subsystem: "com.chaninlaw.Mewt", category: "LevelMonitor")
    private var engine = AVAudioEngine()
    private var running = false
    private var configChangeObserver: NSObjectProtocol?

    /// Callback fires on the main queue with the instantaneous level (0...1).
    var onLevelUpdate: ((Float) -> Void)?

    init() {
        observeConfigurationChanges()
    }

    private func observeConfigurationChanges() {
        if let configChangeObserver {
            NotificationCenter.default.removeObserver(configChangeObserver)
        }
        // AVAudioEngine fires this when its hardware config changes (sample rate, channel count, default
        // device). We have to remove + reinstall the tap to keep up.
        configChangeObserver = NotificationCenter.default.addObserver(
            forName: NSNotification.Name.AVAudioEngineConfigurationChange,
            object: engine,
            queue: .main
        ) { [weak self] _ in
            // Hop onto the main actor explicitly — the observer's
            // closure is non-isolated and we need to touch isolated
            // state (running, engine, debouncer).
            Task { @MainActor [weak self] in
                self?.handleConfigurationChange()
            }
        }
    }

    deinit {
        if let configChangeObserver {
            NotificationCenter.default.removeObserver(configChangeObserver)
        }
    }

    func start() throws {
        guard !running else { return }
        do {
            try startEngine()
        } catch AudioLevelMonitorError.engineStartFailed {
            replaceEngine()
            try startEngine()
            log.notice("Level monitor recovered with a new engine")
        }
    }

    /// An engine created while no mic is connected keeps a placeholder
    /// format (2 ch) on its input node. Once a mic with another format
    /// shows up (AirPods: 1 ch, 24 kHz), every start fails with -10868, and
    /// neither `reset()` nor reinstalling the tap clears it.
    private func replaceEngine() {
        let retired = engine
        engine = AVAudioEngine()
        observeConfigurationChanges()
        // Outlive any callback still in flight from an earlier run.
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { _ = retired }
    }

    private func startEngine() throws {

        // Probe TCC for mic access before we touch AVAudioEngine — the
        // engine returns the same generic `OSStatus = -10851` whether
        // the user denied permission or the format is wrong, so we
        // can't distinguish the two from the engine's error alone.
        switch AVCaptureDevice.authorizationStatus(for: .audio) {
        case .denied, .restricted:
            log.warning("Microphone permission denied; skipping tap install")
            throw AudioLevelMonitorError.permissionDenied
        case .authorized, .notDetermined:
            // `.notDetermined` lets AVAudioEngine prompt the user on
            // first run; if they decline we'll catch it on the next
            // start() via `.denied`.
            break
        @unknown default:
            break
        }

        // Refresh the engine's view of its input device. After a hardware
        // sequence like AirPods-disconnect → USB-connect, the input node
        // can stay bound to the previous device's format and
        // `inputFormat(forBus: 0)` then reports zero channels even when
        // CoreAudio sees the new device live. `reset()` clears node-level
        // state so the next `inputFormat` query re-resolves against the
        // current default device. Safe on a stopped engine; does not
        // recreate the engine instance (per the EXC_BAD_ACCESS lesson on
        // engine recreation in `tasks/lessons.md`).
        engine.reset()

        let input = engine.inputNode
        // `inputFormat(forBus:0)` reflects the actual hardware format. If
        // no default input device is connected (no mic, no AirPods), the
        // HAL returns a zero-channel / zero-rate stub. Calling
        // `installTap` in that state raises an Objective-C exception
        // ("Failed to create tap due to format mismatch") that Swift
        // `try` cannot catch — surface a recoverable Swift error
        // instead so `AppState.start` reports "No microphone detected"
        // gracefully and the rest of the app (overlay, hotkeys) still
        // launches.
        let hwFormat = input.inputFormat(forBus: 0)
        guard hwFormat.channelCount > 0, hwFormat.sampleRate > 0 else {
            log.warning("No input device available; skipping tap install")
            throw AudioLevelMonitorError.noInputDevice
        }

        input.removeTap(onBus: 0)
        // Pass `nil` so AVFoundation uses the bus's current format
        // instead of whatever we'd have cached. Belt-and-suspenders
        // against format mismatch when the input device changed since
        // the last `start()`.
        input.installTap(onBus: 0, bufferSize: 1024, format: nil) { [weak self] buffer, _ in
            self?.process(buffer: buffer)
        }

        engine.prepare()
        do {
            try engine.start()
        } catch {
            // Tear the tap back down so a retry from `AppState` doesn't
            // hit "tap already installed" on the next `start()`.
            input.removeTap(onBus: 0)
            log.error("AVAudioEngine.start() failed: \(error.localizedDescription, privacy: .public)")
            throw AudioLevelMonitorError.engineStartFailed(error)
        }
        running = true
        log.info("AudioLevelMonitor started")
    }

    func stop() {
        guard running else { return }
        engine.inputNode.removeTap(onBus: 0)
        engine.stop()
        running = false
    }

    /// Restart the tap so it picks up the new format / device. Called from
    /// `AVAudioEngineConfigurationChange`. Runs whether or not the engine
    /// is currently running: the post-launch path "no mic at start →
    /// AirPods connect later" depends on this notification firing for an
    /// engine that never successfully started, so guarding on `running`
    /// would silently skip the recovery. `removeTap` and `engine.stop()`
    /// are no-ops when nothing is bound, and `start()` itself early-returns
    /// when `running` is already true, so the unguarded path is safe.
    private func handleConfigurationChange() {
        log.info("Engine configuration changed; reinstalling tap")
        engine.inputNode.removeTap(onBus: 0)
        engine.stop()
        running = false
        do {
            try start()
        } catch AudioLevelMonitorError.noInputDevice {
            // No input on this config-change tick; AppState's CoreAudio
            // device-list listener owns the longer-tail retry sequence
            // (`scheduleLevelMonitorRestart`).
            log.info("Skipping tap restart: no input device after config change")
        } catch {
            log.error("Failed to restart engine after config change: \(error.localizedDescription, privacy: .public)")
        }
    }

    nonisolated private func process(buffer: AVAudioPCMBuffer) {
        guard let channelData = buffer.floatChannelData else { return }
        let channelCount = Int(buffer.format.channelCount)
        let frameLength = Int(buffer.frameLength)
        guard frameLength > 0 else { return }

        var sumSquares: Float = 0
        for ch in 0..<channelCount {
            let samples = channelData[ch]
            for i in 0..<frameLength {
                let s = samples[i]
                sumSquares += s * s
            }
        }
        let total = Float(frameLength * channelCount)
        let rms = (total > 0) ? sqrt(sumSquares / total) : 0
        let level = min(1.0, rms * 4)

        // The tap fires on AVAudioEngine's I/O thread. `onLevelUpdate`
        // is actor-isolated state, so hop to main before invoking it —
        // accessing isolated state from the I/O thread is undefined
        // behaviour and was a likely source of the EXC_BAD_ACCESS we
        // saw on device switches.
        DispatchQueue.main.async { [weak self] in
            self?.onLevelUpdate?(level)
        }
    }
}

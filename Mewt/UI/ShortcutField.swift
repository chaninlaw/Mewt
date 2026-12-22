import AppKit
import KeyboardShortcuts
import SwiftUI

/// Records a shortcut in a themed capsule. The recording itself, including
/// refusing what macOS already uses, is the library's; only its bezel is
/// replaced.
struct ShortcutField: View {
    let name: KeyboardShortcuts.Name
    let onChange: (KeyboardShortcuts.Shortcut?) -> Void
    @State private var isRecording = false

    var body: some View {
        Recorder(name: name, isRecording: $isRecording, onChange: onChange)
            .frame(width: 124, height: 18)
            .padding(.vertical, 4)
            .padding(.horizontal, 6)
            .background(Theme.text.opacity(isRecording ? 0.18 : 0.1), in: .capsule)
            .overlay { Capsule().strokeBorder(Theme.text.opacity(isRecording ? 0.8 : 0), lineWidth: 1.5) }
    }

    private struct Recorder: NSViewRepresentable {
        let name: KeyboardShortcuts.Name
        @Binding var isRecording: Bool
        let onChange: (KeyboardShortcuts.Shortcut?) -> Void

        func makeCoordinator() -> Coordinator { Coordinator() }

        func makeNSView(context: Context) -> KeyboardShortcuts.RecorderCocoa {
            let coordinator = context.coordinator
            let field = KeyboardShortcuts.RecorderCocoa(for: name) { coordinator.onChange($0) }
            field.isBezeled = false
            field.isBordered = false
            field.drawsBackground = false
            field.focusRingType = .none
            field.font = .systemFont(ofSize: 13)
            field.textColor = NSColor(Theme.text)
            coordinator.observe(field)
            return field
        }

        func updateNSView(_ field: KeyboardShortcuts.RecorderCocoa, context: Context) {
            context.coordinator.onChange = onChange
            context.coordinator.onRecordingChange = { isRecording = $0 }
        }

        func sizeThatFits(
            _ proposal: ProposedViewSize, nsView: KeyboardShortcuts.RecorderCocoa, context: Context
        ) -> CGSize? {
            proposal.replacingUnspecifiedDimensions(by: CGSize(width: 124, height: 18))
        }
    }

    @MainActor
    final class Coordinator {
        var onChange: (KeyboardShortcuts.Shortcut?) -> Void = { _ in }
        var onRecordingChange: (Bool) -> Void = { _ in }
        private var observer: (any NSObjectProtocol)?

        /// The library doesn't expose this name. If it ever changes, only
        /// the highlight while recording is lost.
        func observe(_ field: NSTextField) {
            observer = NotificationCenter.default.addObserver(
                forName: Notification.Name("KeyboardShortcuts_recorderActiveStatusDidChange"),
                object: nil, queue: .main
            ) { [weak self, weak field] _ in
                MainActor.assumeIsolated {
                    self?.onRecordingChange(field?.currentEditor() != nil)
                }
            }
        }

        deinit {
            if let observer { NotificationCenter.default.removeObserver(observer) }
        }
    }
}

import KeyboardShortcuts
import SwiftUI

struct SettingsPage: View {
    @Environment(AppState.self) private var appState
    let onBack: () -> Void
    @State private var shortcuts = ShortcutPair.current
    @State private var conflict: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            PageHeader(title: "Settings", onBack: onBack)

            SectionTitle("Shortcuts").padding(.top, 10)
            SettingsRow("Toggle mute") {
                ShortcutField(name: .toggleMute) { save($0, as: \.toggleMute) }
                    .accessibilityLabel("Toggle mute")
            }
            SettingsRow("Push-to-talk", detail: "Hold to talk") {
                ShortcutField(name: .pushToTalk) { save($0, as: \.pushToTalk) }
                    .accessibilityLabel("Push-to-talk")
            }
            if let conflict {
                Text(conflict)
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.warning)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 8)
            }

            SectionTitle("Report a bug").padding(.top, 18)
            ReportBugSection()

            Button { appState.quit() } label: {
                HStack {
                    Text("Quit Mewt").fontWeight(.semibold)
                    Spacer()
                    // Works on every page; see `ContentView`.
                    Text("⌘Q").foregroundStyle(Theme.secondary).accessibilityHidden(true)
                }
            }
            .buttonStyle(RowButtonStyle(minHeight: 30))
            .padding(.top, 8)
        }
        .font(.system(size: 13))
        .padding(Theme.pagePadding)
    }

    /// The recorder has already stored `shortcut`. Undo that when the other
    /// action uses it: one key press would do both.
    private func save(_ shortcut: KeyboardShortcuts.Shortcut?, as action: WritableKeyPath<ShortcutPair, KeyboardShortcuts.Shortcut?>) {
        var changed = shortcuts
        changed[keyPath: action] = shortcut
        if changed.isAmbiguous, let shortcut {
            let isToggle = action == \ShortcutPair.toggleMute
            KeyboardShortcuts.setShortcut(shortcuts[keyPath: action], for: isToggle ? .toggleMute : .pushToTalk)
            conflict = "\(shortcut) is already used for \(isToggle ? "push-to-talk" : "toggle mute")"
        } else {
            shortcuts = changed
            conflict = nil
        }
    }
}

struct ShortcutPair: Equatable {
    var toggleMute: KeyboardShortcuts.Shortcut?
    var pushToTalk: KeyboardShortcuts.Shortcut?

    static var current: ShortcutPair {
        ShortcutPair(
            toggleMute: KeyboardShortcuts.getShortcut(for: .toggleMute),
            pushToTalk: KeyboardShortcuts.getShortcut(for: .pushToTalk)
        )
    }

    var isAmbiguous: Bool { toggleMute != nil && toggleMute == pushToTalk }
}

private struct SectionTitle: View {
    let text: String
    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text)
            .font(.system(size: 12, weight: .medium))
            .foregroundStyle(Theme.secondary)
            .accessibilityAddTraits(.isHeader)
    }
}

private struct SettingsRow<Control: View>: View {
    let title: String
    let detail: String?
    let control: Control

    init(_ title: String, detail: String? = nil, @ViewBuilder control: () -> Control) {
        self.title = title
        self.detail = detail
        self.control = control()
    }

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                if let detail {
                    Text(detail).font(.system(size: 11)).foregroundStyle(Theme.secondary)
                }
            }
            Spacer()
            control
        }
        .frame(minHeight: 44)
        .overlay(alignment: .bottom) { ThemeDivider() }
    }
}

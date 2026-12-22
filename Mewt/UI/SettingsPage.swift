import KeyboardShortcuts
import SwiftUI

struct SettingsPage: View {
    @Environment(AppState.self) private var appState
    let onBack: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            PageHeader(title: "Settings", onBack: onBack)

            VStack(spacing: 8) {
                row("Toggle mute", name: .toggleMute)
                row("Push-to-talk", name: .pushToTalk)
            }

            Text("Push-to-talk forwards the key to the focused app while held. The mic stays open only while the key is down.")
                .font(.system(size: 11))
                .foregroundStyle(Theme.secondary)
                .fixedSize(horizontal: false, vertical: true)

            ThemeDivider()
            ReportBugSection()
            ThemeDivider()

            HStack {
                Spacer()
                // ⌘Q works on every page; see `ContentView`.
                Button("Quit Mewt") { appState.quit() }.controlSize(.small)
            }
        }
        .font(.system(size: 13))
        .padding(Theme.pagePadding)
    }

    private func row(_ title: String, name: KeyboardShortcuts.Name) -> some View {
        HStack {
            Text(title)
            Spacer()
            KeyboardShortcuts.Recorder(for: name).accessibilityLabel(title)
        }
    }
}

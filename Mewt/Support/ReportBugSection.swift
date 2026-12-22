import AppKit
import SwiftUI

/// The "Report a bug" rows in Settings. Both only open a draft (mail app /
/// browser); nothing leaves the Mac until the user sends it themselves.
struct ReportBugSection: View {
    @Environment(AppState.self) private var appState

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            row("Write an email", \.mailtoURL)
                .help("Opens a draft to \(AppDiagnostics.supportEmail)")
            row("Open a public GitHub issue", \.githubIssueURL)
                .help("Opens GitHub in your browser")
            Text("Opens a draft. Nothing is sent until you send it.")
                .font(.system(size: 12))
                .foregroundStyle(Theme.secondary)
                .padding(.top, 10)
        }
    }

    private func row(_ title: String, _ url: KeyPath<AppDiagnostics, URL?>) -> some View {
        Button { open(url) } label: {
            HStack {
                Text(title)
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Theme.secondary)
                    .accessibilityHidden(true)
            }
        }
        .buttonStyle(RowButtonStyle())
        .overlay(alignment: .bottom) { ThemeDivider() }
    }

    private func open(_ url: KeyPath<AppDiagnostics, URL?>) {
        guard let target = appState.diagnostics()[keyPath: url] else { return }
        NSWorkspace.shared.open(target)
    }
}

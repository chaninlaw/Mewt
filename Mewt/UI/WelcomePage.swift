import SwiftUI

struct WelcomePage: View {
    @Environment(AppState.self) private var appState
    let onContinue: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            Image("cat").renderingMode(.template).resizable()
                .foregroundStyle(Theme.live)
                .frame(width: 60, height: 60)
                .accessibilityHidden(true)
            Text("Welcome to Mewt")
                .font(Theme.title(26))
                .accessibilityAddTraits(.isHeader)
                .padding(.top, 10)
            Text("One-click mute for your microphone, right from the menu bar. Live input level, push-to-talk, global hotkeys.")
                .foregroundStyle(Theme.secondary)
                .padding(.top, 8)

            VStack(alignment: .leading, spacing: 10) {
                bullet("lock.shield", "Microphone access is used only to control mute and show input level.")
                bullet("internaldrive", "Audio is processed locally — never recorded, stored, or transmitted.")
                bullet("wifi.slash", "No account, no network, no analytics.")
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, 20)

            Button(primaryButtonTitle, action: onContinue)
                .buttonStyle(PrimaryButtonStyle())
                .keyboardShortcut(.defaultAction)
        }
        .font(.system(size: 13))
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
        .padding(EdgeInsets(top: 24, leading: 24, bottom: 20, trailing: 24))
    }

    private func bullet(_ icon: String, _ text: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Image(systemName: icon)
                .foregroundStyle(Theme.live)
                .frame(width: 20)
                .accessibilityHidden(true)
            Text(text).multilineTextAlignment(.leading)
        }
    }

    private var primaryButtonTitle: String {
        switch appState.micPermissionState {
        case .notDetermined: "Grant Microphone Access"
        case .denied:        "Continue"
        case .granted:       "Get Started"
        }
    }
}

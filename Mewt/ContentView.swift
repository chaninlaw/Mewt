import SwiftUI

struct ContentView: View {
    enum Page: Hashable { case welcome, main, settings, support }

    @Environment(AppState.self) private var appState
    @State private var page: Page

    /// `initialPage` lets the screenshot pipeline open a sub-page
    /// directly; the app always starts on `.main`.
    init(initialPage: Page = .main) {
        _page = State(initialValue: initialPage)
    }

    private var effectivePage: Page {
        appState.hasCompletedWelcome ? page : .welcome
    }

    var body: some View {
        Group {
            switch effectivePage {
            case .welcome:  WelcomePage(onContinue: handleWelcomeContinue)
            case .main:     MainPage(onOpenSettings: { page = .settings }, onOpenSupport: { page = .support })
            case .settings: SettingsPage(onBack: { page = .main })
            case .support:  SupportPage(onBack: { page = .main })
            }
        }
        .frame(width: Theme.width)
        .foregroundStyle(Theme.text)
        // Lime is reserved for a live mic, so plain controls stay neutral.
        .tint(Theme.text)
        // Under the arrow too, so the popover reads as one surface.
        .background(Theme.background, ignoresSafeAreaEdges: .all)
        .background { quitShortcut }
        .environment(\.colorScheme, .dark)
    }

    /// ⌘Q from every page, though the visible button lives in Settings.
    private var quitShortcut: some View {
        Button("Quit Mewt") { appState.quit() }
            .keyboardShortcut("q")
            .opacity(0)
            .accessibilityHidden(true)
    }

    private func handleWelcomeContinue() {
        switch appState.micPermissionState {
        case .notDetermined:
            // System dialog fires here — completion runs after the user
            // taps Allow/Deny, so the welcome card stays mounted until
            // they've actually answered.
            appState.requestMicrophoneAccess { _ in
                appState.completeWelcome()
            }
        case .granted, .denied:
            // Decision already on file; just dismiss the card.
            appState.completeWelcome()
        }
    }
}

#Preview {
    ContentView()
        .environment(AppState())
        .environment(TipStore(backend: StoreKitTipBackend()))
}

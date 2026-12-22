import AppKit
import KeyboardShortcuts
import SwiftUI

struct MainPage: View {
    @Environment(AppState.self) private var appState
    let onOpenSettings: () -> Void
    let onOpenSupport: () -> Void

    var body: some View {
        let summary = appState.popupSummary(
            talkShortcut: KeyboardShortcuts.getShortcut(for: .pushToTalk)?.description
        )
        VStack(spacing: 0) {
            header(summary)
            HeroCat(isAvailable: summary.tone != .unavailable)
                .padding(.top, 8)
            VStack(spacing: 3) {
                Text(summary.title)
                    .font(Theme.title(30))
                    .accessibilityAddTraits(.isHeader)
                Text(summary.subtitle)
                    .foregroundStyle(Theme.secondary)
                    .truncationMode(.middle)
                    .help(summary.subtitle)
            }
            .lineLimit(1)
            .padding(.top, 6)
            actionButton(summary)
                .padding(.top, 16)
            note(summary.note)
                // Reserved even when empty: the popover must not change
                // height as the mic toggles.
                .frame(height: 16)
                .padding(.top, 9)
            if appState.mics.count > 1 {
                ThemeDivider().padding(.top, 12)
                MicList(mics: listedMics).padding(.top, 6)
            }
        }
        .font(.system(size: 13))
        .padding(Theme.pagePadding)
    }

    /// A mic that refused to mute goes first, where scrolling can't hide it.
    private var listedMics: [Mic] {
        guard appState.status == .partlyMuted else { return appState.mics }
        return appState.mics.filter(\.isLive) + appState.mics.filter { !$0.isLive }
    }

    private func header(_ summary: PopupSummary) -> some View {
        HStack(spacing: 6) {
            Circle().fill(color(summary.tone)).frame(width: 7, height: 7).accessibilityHidden(true)
            Text(summary.headline)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(Theme.secondary)
                .lineLimit(1)
                .truncationMode(.middle)
            Spacer()
            Button("Support Mewt", systemImage: "heart", action: onOpenSupport)
                .help("Support Mewt")
            Button("Settings", systemImage: "gearshape", action: onOpenSettings)
                .help("Settings")
                .keyboardShortcut(",")
        }
        .buttonStyle(IconButtonStyle())
        .padding(.trailing, -6)
    }

    private func actionButton(_ summary: PopupSummary) -> some View {
        Button {
            summary.action == .tryAgain ? appState.retryMute() : appState.toggleMute()
        } label: {
            HStack(spacing: 10) {
                Text(label(summary.action))
                if summary.action != .tryAgain,
                   let shortcut = KeyboardShortcuts.getShortcut(for: .toggleMute)?.description {
                    Text(shortcut).font(.system(size: 12, weight: .medium)).accessibilityHidden(true)
                }
            }
        }
        .buttonStyle(PrimaryButtonStyle(fill: summary.tone == .off ? Theme.text : color(summary.tone)))
        .disabled(!summary.isActionEnabled)
        .accessibilityValue(summary.title)
    }

    @ViewBuilder private func note(_ note: PopupSummary.Note?) -> some View {
        Group {
            switch note {
            case .holdToTalk(let shortcut):
                Text("Hold \(shortcut) to talk").foregroundStyle(Theme.secondary)
            case .unmuteAll:
                Button("Unmute all") { appState.toggleMute() }.buttonStyle(LinkButtonStyle())
            case .allowLevel:
                HStack(spacing: 4) {
                    Text("Mewt can’t show your input level").foregroundStyle(Theme.secondary)
                    Button("Allow…", action: allowMicrophone).buttonStyle(LinkButtonStyle())
                }
            case nil:
                Color.clear
            }
        }
        .font(.system(size: 12))
    }

    private func allowMicrophone() {
        if appState.micPermissionState == .notDetermined {
            appState.requestMicrophoneAccess()
        } else if let url = URL(
            string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Microphone"
        ) {
            // macOS asks only once; after that the switch lives here.
            NSWorkspace.shared.open(url)
        }
    }

    private func label(_ action: PopupSummary.Action) -> String {
        switch action {
        case .mute: "Mute"
        case .unmute: "Unmute"
        case .tryAgain: "Try again"
        }
    }

    private func color(_ tone: PopupSummary.Tone) -> Color {
        switch tone {
        case .live: Theme.live
        case .warning: Theme.warning
        case .off, .unavailable: Theme.faint
        }
    }
}

/// Its own view so level updates redraw the cat, not the whole page.
private struct HeroCat: View {
    @Environment(AppState.self) private var appState
    let isAvailable: Bool

    var body: some View {
        Group {
            if isAvailable {
                MascotView(
                    pack: appState.catalog.currentPack(),
                    resources: appState.catalog.currentResources(),
                    status: appState.status,
                    amplitude: appState.smoothedAmplitude,
                    size: 124
                )
            } else {
                Image("cat").renderingMode(.template).resizable()
                    .foregroundStyle(Theme.faint)
                    .frame(width: 124, height: 124)
            }
        }
        // The title right below says the same thing.
        .accessibilityHidden(true)
    }
}

private struct MicList: View {
    let mics: [Mic]
    private static let rowHeight: CGFloat = 26
    private static let visibleRows = 4

    var body: some View {
        if mics.count > Self.visibleRows {
            // Half a row peeks out to show there is more.
            ScrollView { rows }.frame(height: Self.rowHeight * (CGFloat(Self.visibleRows) + 0.5))
        } else {
            rows
        }
    }

    private var rows: some View {
        VStack(spacing: 0) {
            // Two identical mics share a name, so position is the identity.
            ForEach(Array(mics.enumerated()), id: \.offset) { _, mic in
                MicRow(mic: mic)
                    .frame(height: Self.rowHeight)
            }
        }
    }
}

private struct MicRow: View {
    @Environment(AppState.self) private var appState
    let mic: Mic

    var body: some View {
        HStack(spacing: 12) {
            Text(mic.name).lineLimit(1).truncationMode(.middle)
            Spacer()
            if !mic.isLive {
                Text("Muted").foregroundStyle(Theme.secondary)
            } else if appState.isMuted {
                Text("Still on").fontWeight(.semibold).foregroundStyle(Theme.warning)
            } else {
                Text("On").foregroundStyle(Theme.live)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

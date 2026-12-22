import Foundation

/// One microphone as the popover lists it.
struct Mic: Equatable {
    let name: String
    let isDefault: Bool
    let isLive: Bool
}

/// Everything the main page says about the mic, decided in one place so the
/// cat, the words and the button can't disagree.
struct PopupSummary: Equatable {
    enum Tone { case live, off, warning, unavailable }
    enum Action { case mute, unmute, tryAgain }
    /// The single line under the button.
    enum Note: Equatable { case holdToTalk(String), unmuteAll, allowLevel }

    let tone: Tone
    /// Next to the status dot: which mic this is about.
    let headline: String
    let title: String
    let subtitle: String
    let action: Action
    let isActionEnabled: Bool
    let note: Note?

    init(
        status: MicStatus,
        mics: [Mic],
        permission: MicPermissionState,
        canReadLevel: Bool,
        muteFailure: String?,
        talkShortcut: String?
    ) {
        let isMuted = status == .muted || status == .partlyMuted
        guard let mic = mics.first(where: \.isDefault) ?? mics.first else {
            tone = .unavailable
            headline = "Mewt"
            title = "No microphone"
            subtitle = isMuted ? "The next one you connect will be muted" : "Connect one to get started"
            action = isMuted ? .unmute : .mute
            isActionEnabled = false
            note = nil
            return
        }

        let levelNote: Note? = permission == .granted ? nil : .allowLevel
        switch status {
        case .muted:
            tone = .off
            headline = mic.name
            title = "Mic is off"
            subtitle = switch mics.count {
            case 1: "Your mic is muted"
            case 2: "Both mics muted"
            default: "All \(mics.count) mics muted"
            }
            action = .unmute
            isActionEnabled = true
            note = levelNote ?? talkShortcut.map(Note.holdToTalk)
        case .partlyMuted:
            let live = mics.filter(\.isLive)
            tone = .warning
            headline = mics.count == 1 ? mic.name : "\(live.count) of \(mics.count) mics still on"
            title = "Not fully muted"
            subtitle = live.count == 1
                ? "\(live[0].name) didn’t respond to mute"
                : "\(live.count) mics didn’t respond to mute"
            action = .tryAgain
            isActionEnabled = true
            note = .unmuteAll
        case .unmuted, .talking, .pushToTalk:
            tone = .live
            headline = mic.name
            title = "Mic is on"
            if status == .pushToTalk {
                subtitle = "While you hold \(talkShortcut ?? "the key")"
            } else if let muteFailure {
                subtitle = muteFailure
            } else if permission == .granted, !canReadLevel {
                subtitle = "Can’t read the input level"
            } else {
                subtitle = "Apps can hear you"
            }
            action = .mute
            isActionEnabled = status != .pushToTalk
            note = levelNote
        }
    }
}

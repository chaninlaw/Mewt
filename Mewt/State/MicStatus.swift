import Foundation

/// Single source of truth for the mic's user-facing state.
/// Derived in `AppState` from the primitive inputs (`isMuted`, `pttActive`,
/// `isTalkingNow`) so the menu-bar icon, menu label, and mascot image all
/// agree by construction.
enum MicStatus: Equatable, CaseIterable {
    case unmuted
    case muted
    /// The user asked for mute, but at least one mic is still live.
    case partlyMuted
    case talking
    case pushToTalk
}

extension MicStatus {
    var label: String {
        switch self {
        case .unmuted:    "Unmuted"
        case .muted:      "Muted"
        case .partlyMuted: "Not fully muted"
        case .talking:    "Talking"
        case .pushToTalk: "Push-to-Talk"
        }
    }

    var emoji: String {
        switch self {
        case .unmuted:    "😺"
        case .muted:      "😴"
        case .partlyMuted: "🙀"
        case .talking:    "😸"
        case .pushToTalk: "🗣️"
        }
    }

    /// Asset-catalog image name (not an SF Symbol) for the menu-bar
    /// status item. Cat glyph by default; muted swaps to a bare
    /// `paw-print` because a sleeping/quiet paw reads more clearly
    /// than a cat-with-paw-badge at 18pt menu-bar size.
    var menuBarMainSymbol: String {
        switch self {
        case .muted:  "paw-print"
        default:      "cat"
        }
    }

    /// SF Symbol composited over the main glyph. Only `partlyMuted` needs
    /// one: every other state is carried by the glyph or its animation, but
    /// a warning can't rely on color alone.
    var menuBarBadgeSymbol: String? {
        self == .partlyMuted ? "exclamationmark.circle.fill" : nil
    }
}

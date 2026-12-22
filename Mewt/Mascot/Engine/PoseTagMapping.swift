import Foundation

/// Pure mapping from logical mic state to which sprite tag to render.
/// Replaces `MascotPose.from(_:)` from Phase 2 — same role, far less
/// surface area now that visual variation is asset-driven.
enum PoseTagMapping {
    static func tag(for status: MicStatus) -> PoseTag {
        switch status {
        case .unmuted:    return .unmuted
        case .muted:      return .muted
        // The mic is live, so never show the resting pose.
        case .partlyMuted: return .unmuted
        case .talking:    return .talking
        case .pushToTalk: return .pushToTalk
        }
    }
}

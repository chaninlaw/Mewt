import Testing
@testable import Mewt

@MainActor
@Suite("PoseTagMapping")
struct PoseTagMappingTests {
    @Test("unmuted → .unmuted")
    func unmutedMapping() {
        #expect(PoseTagMapping.tag(for: .unmuted) == .unmuted)
    }

    @Test("muted → .muted")
    func mutedMapping() {
        #expect(PoseTagMapping.tag(for: .muted) == .muted)
    }

    @Test("talking → .talking")
    func talkingMapping() {
        #expect(PoseTagMapping.tag(for: .talking) == .talking)
    }

    @Test("pushToTalk → .pushToTalk")
    func pushToTalkMapping() {
        #expect(PoseTagMapping.tag(for: .pushToTalk) == .pushToTalk)
    }

    @Test("partlyMuted never uses the resting pose")
    func partlyMutedMapping() {
        #expect(PoseTagMapping.tag(for: .partlyMuted) == .unmuted)
    }

    @Test("Every other MicStatus maps to a distinct PoseTag")
    func everyStatusMaps() {
        // Explicit closure (instead of `.map(PoseTagMapping.tag(for:))`)
        // so isolation infers from the enclosing `@MainActor` function
        // — method-reference form leaks into a nonisolated context and
        // trips the strict-concurrency warning.
        let tags = Set(MicStatus.allCases.filter { $0 != .partlyMuted }.map { PoseTagMapping.tag(for: $0) })
        #expect(tags.count == MicStatus.allCases.count - 1)
    }
}

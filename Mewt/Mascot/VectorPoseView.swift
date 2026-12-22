import SwiftUI

/// SwiftUI vector mascot used by `SymbolPackSource`-style packs. While the
/// mic is live the cat is a level meter: lime rises inside it with the
/// voice. Muted swaps to a bare `paw-print`, so on and off differ in shape
/// and not only in color. Sprite-driven packs keep the engine via
/// `PoseRenderer`; dispatch happens at the call site in `MascotView`.
struct VectorPoseView: View {
    let status: MicStatus
    var amplitude: Double = 0
    var size: CGFloat = 64

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Group {
            if status == .muted {
                glyph("paw-print").foregroundStyle(Theme.text)
            } else {
                meter
            }
        }
        .frame(width: size, height: size)
        .transition(reduceMotion ? .opacity : .opacity.combined(with: .scale(scale: 0.92)))
        .animation(.smooth(duration: 0.25), value: status == .muted)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(status.label)
    }

    private var meter: some View {
        let fill = CatMeter.fill(status: status, amplitude: amplitude, reduceMotion: reduceMotion)
        return ZStack(alignment: .bottom) {
            Theme.faint
            Rectangle()
                .fill(status == .partlyMuted ? Theme.warning : Theme.live)
                .frame(height: size * fill)
                .animation(reduceMotion ? nil : .linear(duration: 0.1), value: fill)
        }
        .mask { glyph("cat") }
    }

    private func glyph(_ name: String) -> some View {
        Image(name).renderingMode(.template).resizable().aspectRatio(contentMode: .fit)
    }
}

/// How full the cat is, as a fraction of its height.
enum CatMeter {
    /// A live mic in a silent room still shows color, or it would look off.
    static let quiet = 0.22
    static let warning = 0.36
    /// The one "talking" level when Reduce Motion is on.
    static let steadyTalking = 0.66

    static func fill(status: MicStatus, amplitude: Double, reduceMotion: Bool) -> Double {
        switch status {
        case .muted: return 0
        case .partlyMuted: return warning
        case .unmuted, .talking, .pushToTalk: break
        }
        let level = min(max(amplitude, 0), 1)
        if reduceMotion {
            let isTalking = status == .talking || level >= AmplitudeGate.defaultEnter
            return isTalking ? steadyTalking : quiet
        }
        // Speech sits low on the linear scale; the curve gives it room.
        return quiet + (1 - quiet) * pow(level, 0.6)
    }
}

#Preview("All states") {
    HStack(spacing: 12) {
        ForEach(MicStatus.allCases, id: \.self) { status in
            VStack {
                VectorPoseView(status: status, amplitude: 0.3, size: 64)
                    .frame(width: 64, height: 64)
                    .background(Theme.ink, in: .rect(cornerRadius: 8))
                Text(status.label).font(.caption2)
            }
        }
    }
    .padding()
}

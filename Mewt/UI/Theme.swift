import SwiftUI

/// Graphite, off-white and lime, shared with Mewt's sibling app Hark.
/// Lime means the mic is live, off-white that it is off, orange that a mic
/// needs attention. The popover is always dark.
enum Theme {
    static let text = Color(red: 0.949, green: 0.953, blue: 0.933)
    static let secondary = text.opacity(0.68)
    static let faint = text.opacity(0.24)
    static let hairline = text.opacity(0.12)
    static let live = Color(red: 0.784, green: 0.902, blue: 0.290)
    static let warning = Color(red: 1.0, green: 0.604, blue: 0.361)
    static let ink = Color(red: 0.071, green: 0.075, blue: 0.071)
    static let backgroundTop = Color(red: 0.173, green: 0.176, blue: 0.173)
    static let background = LinearGradient(colors: [backgroundTop, ink], startPoint: .top, endPoint: .bottom)
    static let width: CGFloat = 340
    static let pagePadding = EdgeInsets(top: 12, leading: 16, bottom: 14, trailing: 16)

    static func title(_ size: CGFloat) -> Font {
        .system(size: size, weight: .medium, design: .serif)
    }
}

/// The one filled button on a page.
struct PrimaryButtonStyle: ButtonStyle {
    var fill = Theme.live
    @Environment(\.isEnabled) private var isEnabled
    @State private var isHovered = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 14, weight: .semibold))
            .foregroundStyle(isEnabled ? Theme.ink : Theme.secondary)
            .frame(maxWidth: .infinity, minHeight: 40)
            .background(isEnabled ? fill : Theme.hairline, in: .capsule)
            .brightness(configuration.isPressed ? -0.08 : isHovered && isEnabled ? 0.05 : 0)
            .contentShape(.capsule)
            .onHover { isHovered = $0 }
    }
}

struct IconButtonStyle: ButtonStyle {
    @State private var isHovered = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .labelStyle(.iconOnly)
            .font(.system(size: 13, weight: .medium))
            .foregroundStyle(Theme.text)
            .frame(width: 28, height: 28)
            .background(Theme.text.opacity(configuration.isPressed ? 0.2 : isHovered ? 0.12 : 0), in: .circle)
            .contentShape(.circle)
            .onHover { isHovered = $0 }
    }
}

/// A quiet action in a line of text.
struct LinkButtonStyle: ButtonStyle {
    @State private var isHovered = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .fontWeight(.semibold)
            .foregroundStyle(Theme.live.opacity(configuration.isPressed ? 0.7 : 1))
            .underline(isHovered)
            .contentShape(.rect.inset(by: -6))
            .onHover { isHovered = $0 }
    }
}

/// A full-width row in a list. The highlight reaches past the text so the
/// text itself stays on the page's margins.
struct RowButtonStyle: ButtonStyle {
    var minHeight: CGFloat = 42
    @Environment(\.isEnabled) private var isEnabled
    @State private var isHovered = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .frame(maxWidth: .infinity, minHeight: minHeight)
            .background {
                Theme.text.opacity(configuration.isPressed ? 0.14 : isHovered && isEnabled ? 0.07 : 0)
                    .clipShape(.rect(cornerRadius: 8))
                    .padding(.horizontal, -8)
            }
            .contentShape(.rect)
            .onHover { isHovered = $0 }
    }
}

struct ThemeDivider: View {
    var body: some View {
        Rectangle().fill(Theme.hairline).frame(height: 1).accessibilityHidden(true)
    }
}

/// Back button and title of every sub-page.
struct PageHeader: View {
    var title: String?
    let onBack: () -> Void

    var body: some View {
        HStack(spacing: 4) {
            Button("Back", systemImage: "chevron.left", action: onBack)
                .buttonStyle(IconButtonStyle())
                .keyboardShortcut(.cancelAction)
            if let title {
                Text(title).font(Theme.title(17)).accessibilityAddTraits(.isHeader)
            }
        }
        .padding(.leading, -8)
    }
}

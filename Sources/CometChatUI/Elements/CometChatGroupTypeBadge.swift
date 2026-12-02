import SwiftUI

/// The private / password badge on a group's avatar — v5's look.
///
/// v5 draws it with its status indicator: a 13pt disc with a 2pt ring, a shield
/// on `success` for a private group and a lock on `warning` for a password one,
/// the glyph at 60% of the disc. A public group has none. It is not a presence
/// dot — the message header shows presence as text, never as a dot on a user.
///
/// Token-based, not tied to a component's resolved style (traps.md: a shared
/// element must take tokens).
public struct CometChatGroupTypeBadge: View {
    private let type: ChatGroup.GroupType
    private let size: CGFloat
    private let ringWidth: CGFloat
    private let ringColor: Color
    private let discColor: Color
    private let glyphTint: Color
    private let icon: Image

    /// `nil` for a public group, which has no badge.
    public init?(type: ChatGroup.GroupType, size: CGFloat, ringWidth: CGFloat, ringColor: Color,
                 discColor: Color, glyphTint: Color, icon: Image? = nil) {
        guard type != .public else { return nil }
        self.type = type; self.size = size; self.ringWidth = ringWidth; self.ringColor = ringColor
        self.discColor = discColor; self.glyphTint = glyphTint
        self.icon = icon ?? Image(systemName: type == .private ? "shield.fill" : "lock.fill")
    }

    public var body: some View {
        Circle()
            .fill(discColor)
            .overlay(icon.resizable().scaledToFit().foregroundStyle(glyphTint).padding(size * 0.2))
            .overlay(Circle().stroke(ringColor, lineWidth: ringWidth))
            .frame(width: size, height: size)
            // The group's type is spoken with its name, on the header's title
            // element; a separate element here would only add a stop.
            .accessibilityHidden(true)
    }
}

#Preview("Group badge — private, password") {
    HStack(spacing: 20) {
        CometChatGroupTypeBadge(type: .private, size: 13, ringWidth: 2, ringColor: .white,
                                discColor: .green, glyphTint: .white)
        CometChatGroupTypeBadge(type: .password, size: 13, ringWidth: 2, ringColor: .white,
                                discColor: .orange, glyphTint: .white)
    }
    .padding()
}

import SwiftUI

/// The moderation warning's style — Compose's `CometChatModerationViewStyle`
/// (`shared/moderation/CometChatModerationViewStyle.kt`), sparse as every style here.
///
/// **Inert**, as on Compose: `MessageBubbleStyle.moderationViewStyle` carries it and nothing reads
/// it — the warning always draws v5's colours (android-bugs.md L111). Kept for API parity.
public struct ModerationViewStyle: Equatable, Sendable {
    public var backgroundColor: Color?
    public var textColor: Color?
    /// Compose's `textStyle`.
    public var font: Font?
    public var iconTint: Color?

    public init(backgroundColor: Color? = nil, textColor: Color? = nil, font: Font? = nil,
                iconTint: Color? = nil) {
        self.backgroundColor = backgroundColor; self.textColor = textColor
        self.font = font; self.iconTint = iconTint
    }
}

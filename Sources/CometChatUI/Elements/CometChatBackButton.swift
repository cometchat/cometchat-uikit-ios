import SwiftUI

/// The back chevron, shared by every component that has one.
///
/// Extracted from `CometChatListScaffold` so the message header does not re-learn
/// the two things this button already got wrong once:
///
/// - Its label is "Back", not the screen title. It was labelled
///   `CometChatStrings.chats`, so VoiceOver announced the back button as "Chats",
///   identical to the title beside it — telling a user nothing about what it does.
/// - It must not sit under a container `.onTapGesture`: a parent gesture swallows
///   a plain `Button`'s tap, and `onBack` never fired while the chevron looked
///   perfectly normal. Scope any dismissal gesture to something else.
///
/// It draws exactly the glyph the scaffold always drew; a caller that needs a
/// larger hit area frames it itself, so the scaffold's layout is unchanged.
public struct CometChatBackButton: View {
    private let icon: Image?
    private let tint: Color
    private let tapArea: EdgeInsets?
    private let action: () -> Void

    /// - Parameter tapArea: padding folded into the button's own label, so the
    ///   tap target grows with it and fills the caller's height. `nil` draws the
    ///   bare glyph — what the scaffold has always drawn.
    public init(icon: Image? = nil, tint: Color, tapArea: EdgeInsets? = nil,
                action: @escaping () -> Void) {
        self.icon = icon; self.tint = tint; self.tapArea = tapArea; self.action = action
    }

    public var body: some View {
        Button(action: action) {
            if let tapArea {
                glyph.padding(tapArea).frame(maxHeight: .infinity).contentShape(Rectangle())
            } else {
                glyph
            }
        }
        .accessibilityLabel(CometChatStrings.back)
        .accessibilityIdentifier("cometchat.back")
    }

    private var glyph: some View {
        (icon ?? Image(systemName: "chevron.backward"))
            .font(.system(size: 17, weight: .semibold))
            .foregroundStyle(tint)
    }
}

import SwiftUI
import CometChatCore

/// The remark field — v5's 90 pt text view (`CometChatFlagMessage.swift:183-194`, `:241-249` on
/// master-v5): `background2`, radius 8, a 1 pt `strokeDefault` border, `buttonRegular` text,
/// and a `textTertiary` placeholder while it is empty. No length limit and no counter
/// (android-bugs.md B-8).
public struct FlagMessageRemarkField: View {

    @Binding var text: String
    let placeholder: String?
    let style: CometChatFlagMessageStyle

    /// Creates the field.
    ///
    /// - Parameters:
    ///   - text: the remark, written on every keystroke.
    ///   - placeholder: shown while the remark is empty; `nil` is "Provide additional context
    ///     for your report…".
    ///   - style: the field's appearance (the `remarkField…` properties).
    public init(text: Binding<String>, placeholder: String? = nil,
                style: CometChatFlagMessageStyle = .init()) {
        _text = text
        self.placeholder = placeholder
        self.style = style
    }

    @Environment(\.cometChatTheme) private var theme
    @Environment(\.colorScheme) private var colorScheme

    public var body: some View {
        FlagMessageRemarkEditor(text: $text, placeholder: FlagMessageMapper.remarkHint(placeholder),
                                style: ResolvedFlagMessageStyle(style, theme: theme, colorScheme: colorScheme))
    }
}

/// The field over a resolved style — what the dialog draws.
struct FlagMessageRemarkEditor: View {
    @Binding var text: String
    let placeholder: String
    let style: ResolvedFlagMessageStyle

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: M.remarkCornerRadius)
        ZStack(alignment: .topLeading) {
            TextEditor(text: $text)
                .font(style.remarkFieldTextStyle)
                .foregroundStyle(style.remarkFieldTextColor)
                .scrollContentBackground(.hidden)
                .padding(.horizontal, M.remarkInsetHorizontal - 5)   // the text view's 5 pt line padding
                .padding(.vertical, M.remarkInsetVertical - 8)       // and its 8 pt container inset
                .accessibilityLabel(placeholder)
                .accessibilityIdentifier("cometchat.flagMessage.remark")
            Text(placeholder)
                .font(style.remarkFieldTextStyle)
                .foregroundStyle(style.remarkFieldHintTextColor)
                .padding(M.placeholderInset)
                .opacity(text.isEmpty ? 1 : 0)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
        .frame(height: M.remarkHeight)
        .background(shape.fill(style.remarkFieldBackgroundColor))
        .overlay(shape.strokeBorder(style.remarkFieldStrokeColor, lineWidth: 1))
        .clipShape(shape)
    }
}

private typealias M = FlagMessageMetrics

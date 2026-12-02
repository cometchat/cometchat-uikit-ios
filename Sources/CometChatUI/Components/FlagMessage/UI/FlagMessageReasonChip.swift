import SwiftUI
import CometChatCore

/// One reason chip — v5's `FlagMessageCell` (`FlagMessageCell.swift` on master-v5): its text
/// in `bodyRegular`, 34 pt tall and its text plus 28 wide, clamped to the width it is given,
/// radius 14 and a 1 pt border; selected, `extendedPrimary100` / `extendedPrimary200` /
/// `textHighlight`, else `background1` / `strokeDefault` / `textPrimary`.
public struct FlagMessageReasonChip: View {

    let text: String
    let isSelected: Bool
    let style: CometChatFlagMessageStyle
    let action: () -> Void

    /// Creates a chip.
    ///
    /// - Parameters:
    ///   - text: what the chip says — `FlagMessageMapper`'s text for the reason.
    ///   - isSelected: draws the selected appearance and carries the selected trait.
    ///   - style: the chip's appearance (the `chip…` properties).
    ///   - action: the chip was tapped.
    public init(text: String, isSelected: Bool, style: CometChatFlagMessageStyle = .init(),
                action: @escaping () -> Void) {
        self.text = text
        self.isSelected = isSelected
        self.style = style
        self.action = action
    }

    @Environment(\.cometChatTheme) private var theme
    @Environment(\.colorScheme) private var colorScheme

    public var body: some View {
        FlagMessageChipBody(text: text, isSelected: isSelected,
                            style: ResolvedFlagMessageStyle(style, theme: theme, colorScheme: colorScheme),
                            action: action)
    }
}

/// The chip over a resolved style — what the dialog draws, once per reason.
struct FlagMessageChipBody: View {
    let text: String
    let isSelected: Bool
    let style: ResolvedFlagMessageStyle
    let action: () -> Void

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: style.chipCornerRadius)
        Button(action: action) {
            Text(text)
                .font(style.chipTextStyle)
                .foregroundStyle(isSelected ? style.chipActiveTextColor : style.chipInactiveTextColor)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .padding(.horizontal, FlagMessageMetrics.chipExtraWidth / 2)
                .frame(height: FlagMessageMetrics.chipHeight)
                .background(shape.fill(isSelected ? style.chipActiveBackgroundColor
                                                  : style.chipInactiveBackgroundColor))
                .overlay(shape.strokeBorder(isSelected ? style.chipActiveBorderColor
                                                       : style.chipInactiveBorderColor,
                                            lineWidth: style.chipStrokeWidth))
                .cometChatMinimumHitArea()
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    }
}

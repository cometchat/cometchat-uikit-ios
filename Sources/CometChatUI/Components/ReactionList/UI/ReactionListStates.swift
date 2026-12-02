import SwiftUI

/// The error text — v5's `addErrorView` (`CometChatReactionList.swift:148-163`): centred,
/// multi-line, 16 pt side insets, over the whole row area.
struct ReactionListErrorState: View {
    let text: String
    let style: ResolvedReactionListStyle

    var body: some View {
        Text(verbatim: text)
            .font(style.errorTextStyle)
            .foregroundStyle(style.errorTextColor)
            .multilineTextAlignment(.center)
            .padding(.horizontal, ReactionListMetrics.errorInset)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .accessibilityIdentifier("cometchat.reactionList.error")
    }
}

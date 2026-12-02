import SwiftUI
import CometChatCore

// Where the AI surfaces sit in the list, and the agent chat's empty and loading states (plan §2.3;
// states 32–34, 38). Compose's `CometChatMessageList.kt` decides each from its parameters and the
// view model's states; the panels themselves are `MessageListAI.swift`.

extension CometChatMessageList {

    /// A main-list agent chat without `loadLastAgentConversation` — what the connected list
    /// passes as `olderPaginationSuppressed` (ML `:1400-1402`). Its loading state draws nothing:
    /// the greeting follows (`:1670-1677`).
    var isAgentMainConversation: Bool { isAgentChat && olderPaginationSuppressed }

    /// State 32: the starter is on, and the store has asked for starters
    /// (`CometChatMessageList.kt:1684-1686`).
    var showsConversationStarter: Bool { enableConversationStarter && !conversationStarterUIState.isIdle }
    /// State 33 (`:2073-2074`).
    var showsSmartReplies: Bool { enableSmartReplies && !smartRepliesUIState.isIdle }
    /// State 34 (`:2043-2045`).
    var showsConversationSummary: Bool { enableConversationSummary && !conversationSummaryUIState.isIdle }

    var scaffoldHidesLoading: Bool { isLoadingStateHidden || isAgentMainConversation }
    /// The starter replaces the empty view whatever `hideEmptyState` says (`:1688` is checked
    /// before `!hideEmptyState` at `:1729`).
    var scaffoldHidesEmpty: Bool { showsConversationStarter ? false : isEmptyStateHidden }

    /// The empty state's copy — Core's rule, the agent's greeting in an agent chat.
    var emptyCopy: MessageListEmptyCopy {
        MessageListEmptyCopy.resolve(chatName: chatName, isAgentChat: isAgentChat, greeting: agentGreeting)
    }

    /// The empty state (`:1681-1743`): the starter first; else the integrator's view; else, in an
    /// agent chat, the greeting; else the scaffold's default.
    var resolvedEmptyView: (() -> AnyView)? {
        if showsConversationStarter { return { AnyView(starterPanel) } }
        if let custom = emptyView ?? envEmptyView { return custom }
        if isAgentChat {
            let copy = emptyCopy
            let name = agentGreeting?.name ?? chatName ?? ""
            let url = agentGreeting?.avatarURL
            let list = self
            return {
                AnyView(MessageListAgentGreeting(copy: copy, name: name, avatarURL: url,
                                                 onSuggestionClick: list.agentSuggestionTapped))
            }
        }
        return nil
    }

    // MARK: What a tap does — the ComposeMessage seam

    /// A starter goes to `onConversationStarterClick` when there is one, else becomes
    /// `ComposeMessage(text)` through `onComposeMessage` — the seam the composer writes into its
    /// input (composer VM `:1821-1825`) — and the starters are cleared either way
    /// (`CometChatMessageList.kt:1690-1705`).
    func conversationStarterTapped(_ text: String, _ position: Int) {
        if let custom = onConversationStarterClick { custom(text, position) } else { onComposeMessage?(text) }
        onClearConversationStarter?()
    }

    /// The same for a smart reply, then the replies are cleared (`:2078-2093`).
    func smartReplyTapped(_ text: String, _ position: Int) {
        if let custom = onSmartReplyClick { custom(text, position) } else { onComposeMessage?(text) }
        onClearSmartReplies?()
    }

    /// An agent's suggested message always composes; no callback can intercept it (`:1734-1741`).
    func agentSuggestionTapped(_ text: String) {
        onComposeMessage?(text)
    }

    /// Compose's starter box: the panel centred in the empty state, 16 in (`:1706-1727`).
    @ViewBuilder var starterPanel: some View {
        let tap: (String, Int) -> Void = conversationStarterTapped
        Group {
            if let custom = conversationStarterView {
                custom(conversationStarterUIState, tap)
            } else {
                CometChatAIConversationStarterView(uiState: conversationStarterUIState,
                                                   style: conversationStarterStyle, onClick: tap)
            }
        }
        .padding(MessageListAIMetrics.starterInset)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    /// State 34, over the top of the rows, 16 / 8 in (`:2047-2068`). Nil when it is not shown.
    var summaryPanel: AnyView? {
        guard showsConversationSummary else { return nil }
        let dismiss: () -> Void = { [onDismissConversationSummary] in onDismissConversationSummary?() }
        let panel: AnyView = conversationSummaryView.map { $0(conversationSummaryUIState, dismiss) }
            ?? AnyView(CometChatAIConversationSummaryView(uiState: conversationSummaryUIState,
                                                          style: conversationSummaryStyle, onCloseClick: dismiss))
        return AnyView(panel.padding(MessageListAIMetrics.summaryInsets))
    }

    /// State 33, over the bottom of the rows, 8 in (`:2076-2117`). Nil when it is not shown.
    var smartRepliesPanel: AnyView? {
        guard showsSmartReplies else { return nil }
        let tap: (String, Int) -> Void = smartReplyTapped
        let close: () -> Void = { [onClearSmartReplies] in onClearSmartReplies?() }
        let panel: AnyView = smartRepliesView.map { $0(smartRepliesUIState, tap, close) }
            ?? AnyView(CometChatAISmartRepliesView(uiState: smartRepliesUIState, style: smartRepliesStyle,
                                                   onClick: tap, onCloseClick: close))
        return AnyView(panel.padding(MessageListAIMetrics.smartRepliesInsets))
    }
}

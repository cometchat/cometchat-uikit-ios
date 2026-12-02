import SwiftUI
import CometChatCore

// Modifier-based slot injection and visibility for the AI assistant chat history — the contract of
// ConversationSlots.swift, namespaced `cometChatAIAssistantChatHistory*`:
//
//   · these ADD to the initialiser parameters and never replace them
//   · an explicit initialiser argument WINS over a modifier
//   · hidden elements UNION with the initialiser's flags
//
// Compose's three state slots (`emptyStateView`, `errorStateView`, `loadingStateView`, C `:89-91`)
// under the Kit's names, and the View toolkit's two visibility setters
// (`setEmptyStateVisibility`, `setErrorStateVisibility`, K `:763-776`).

/// Which parts of the chat history are hidden — the SwiftUI-native form of `hideEmptyState` /
/// `hideErrorState`. Android has no loading switch, so neither does this.
public struct AIAssistantChatHistoryElement: OptionSet, Sendable {
    public let rawValue: Int
    public init(rawValue: Int) { self.rawValue = rawValue }

    public static let emptyState = AIAssistantChatHistoryElement(rawValue: 1 << 0)
    public static let errorState = AIAssistantChatHistoryElement(rawValue: 1 << 1)
}

extension EnvironmentValues {
    @Entry public var cometChatHiddenAIAssistantChatHistoryElements: AIAssistantChatHistoryElement = []
    @Entry public var cometChatAIAssistantChatHistoryLoadingView: (() -> AnyView)?
    @Entry public var cometChatAIAssistantChatHistoryEmptyView: (() -> AnyView)?
    @Entry public var cometChatAIAssistantChatHistoryErrorView: (() -> AnyView)?
    /// "Now" for the date headers — the storybook pins it; `nil` is the clock.
    @Entry package var cometChatAIAssistantChatHistoryNow: Date?
}

extension View {

    /// Hides parts of every chat history in this subtree. Unions with the initialiser's flags: a
    /// subtree may hide more, never reveal less.
    public func cometChatAIAssistantChatHistoryHidden(_ elements: AIAssistantChatHistoryElement) -> some View {
        environment(\.cometChatHiddenAIAssistantChatHistoryElements, elements)
    }

    /// Replaces the thirty-row shimmer (Compose `loadingStateView`).
    public func cometChatAIAssistantChatHistoryLoadingView<V: View>(
        @ViewBuilder _ content: @escaping () -> V
    ) -> some View {
        environment(\.cometChatAIAssistantChatHistoryLoadingView) { AnyView(content()) }
    }

    /// Replaces the empty state (Compose `emptyStateView`). The New Chat row stays.
    public func cometChatAIAssistantChatHistoryEmptyView<V: View>(
        @ViewBuilder _ content: @escaping () -> V
    ) -> some View {
        environment(\.cometChatAIAssistantChatHistoryEmptyView) { AnyView(content()) }
    }

    /// Replaces the error state (Compose `errorStateView`). No retry argument — the View toolkit
    /// ships none (H17).
    public func cometChatAIAssistantChatHistoryErrorView<V: View>(
        @ViewBuilder _ content: @escaping () -> V
    ) -> some View {
        environment(\.cometChatAIAssistantChatHistoryErrorView) { AnyView(content()) }
    }
}

import SwiftUI

// Modifier-based slot injection for the sticker keyboard — the same contract as
// UserSlots.swift, namespaced `cometChatStickerKeyboard*`:
//
//   · these ADD to the initialiser parameters and never replace them
//   · an explicit initialiser argument WINS over a modifier
//
// Compose has parameters only; the modifiers are the blueprint's API shape
// (exception E3) and change nothing unless used.

extension EnvironmentValues {
    /// The view `.cometChatStickerKeyboardLoadingView(_:)` sets;
    /// replaces the shimmer.
    @Entry public var cometChatStickerKeyboardLoadingView: (() -> AnyView)?
    /// The view `.cometChatStickerKeyboardEmptyView(_:)` sets;
    /// replaces the empty state.
    @Entry public var cometChatStickerKeyboardEmptyView: (() -> AnyView)?
    /// The view `.cometChatStickerKeyboardErrorView(_:)` sets;
    /// replaces the error state and is handed the retry action.
    @Entry public var cometChatStickerKeyboardErrorView: ((@escaping () -> Void) -> AnyView)?
}

extension View {

    /// Replaces the shimmer.
    public func cometChatStickerKeyboardLoadingView<V: View>(
        @ViewBuilder _ content: @escaping () -> V
    ) -> some View {
        environment(\.cometChatStickerKeyboardLoadingView) { AnyView(content()) }
    }

    /// Replaces the empty state's title and subtitle.
    public func cometChatStickerKeyboardEmptyView<V: View>(
        @ViewBuilder _ content: @escaping () -> V
    ) -> some View {
        environment(\.cometChatStickerKeyboardEmptyView) { AnyView(content()) }
    }

    /// Replaces the error state. `onRetry` fetches again — call it from your button.
    public func cometChatStickerKeyboardErrorView<V: View>(
        @ViewBuilder _ content: @escaping (_ onRetry: @escaping () -> Void) -> V
    ) -> some View {
        environment(\.cometChatStickerKeyboardErrorView) { retry in AnyView(content(retry)) }
    }
}

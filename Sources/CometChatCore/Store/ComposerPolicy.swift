import Foundation

/// The behaviour hooks Android's composer view model exposes as `open fun` —
/// `startTyping()` and `endTyping()` (`CometChatMessageComposerViewModel.kt:1695, 1713`) —
/// as a **value**, following `ConversationsPolicy` (plan D4).
///
/// Android:
///
/// ```kotlin
/// class MyVM(…) : CometChatMessageComposerViewModel(…) {
///     override fun startTyping() { if (allowed) super.startTyping() }
/// }
/// ```
///
/// iOS:
///
/// ```swift
/// MessageComposerStore(policy: .init(
///     startTyping: { store in if allowed { store.defaultStartTyping() } }
/// ))
/// ```
///
/// Each hook receives the store, because Android's overrides run on the view model and
/// reach its `super` implementation: ``MessageComposerStore/defaultStartTyping()`` and
/// ``MessageComposerStore/defaultEndTyping()`` are that `super`. `.init()` is the shipping
/// behaviour — each hook calls its default.
///
/// `maxAttachmentCount` is deliberately not here: it is the server's setting, read-only
/// (plan D4).
public struct ComposerPolicy: Sendable {

    /// Android: `open fun startTyping()` — VM:1695. Called on every keystroke by the
    /// toolkits, and by nothing else in the store. Default: the store's
    /// ``MessageComposerStore/defaultStartTyping()``.
    public var startTyping: @MainActor @Sendable (MessageComposerStore) -> Void

    /// Android: `open fun endTyping()` — VM:1713. Called by the toolkits, by the store's
    /// 1,000 ms debounce and by ``MessageComposerStore/release()``. Default: the store's
    /// ``MessageComposerStore/defaultEndTyping()``.
    public var endTyping: @MainActor @Sendable (MessageComposerStore) -> Void

    /// A policy with either hook replaced; an omitted hook runs the store's default.
    public init(
        startTyping: @escaping @MainActor @Sendable (MessageComposerStore) -> Void = { $0.defaultStartTyping() },
        endTyping: @escaping @MainActor @Sendable (MessageComposerStore) -> Void = { $0.defaultEndTyping() }
    ) {
        self.startTyping = startTyping
        self.endTyping = endTyping
    }

    /// Shipping behaviour.
    public static let `default` = ComposerPolicy()
}

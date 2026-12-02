import Foundation

/// The reaction list's two behaviour values (reactionlist/CometChatCore.md §5). Values, not
/// closures: Android's view model declares no `open fun` to mirror. Set on an injected
/// ``CometChatReactionListStore``; `.init()` is the shipping behaviour.
public struct ReactionListPolicy: Sendable {
    /// The page size when no builder is supplied — Android's `DEFAULT_LIMIT` (`VM:42`).
    public var pageLimit: Int = 10
    /// Error codes a fetch failure is **not** shown for — Android's `ERROR_REQUEST_IN_PROGRESS`
    /// (`VM:322`). The iOS SDK declares no such code (RL-Q08), so this is empty and every
    /// failure reaches `.error` until the device spike names one.
    public var requestInProgressErrorCodes: Set<String> = []

    public init(pageLimit: Int = 10, requestInProgressErrorCodes: Set<String> = []) {
        self.pageLimit = pageLimit
        self.requestInProgressErrorCodes = requestInProgressErrorCodes
    }
}

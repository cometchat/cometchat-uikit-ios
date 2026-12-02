import CometChatCore

extension CometChatThreadSubscription {

    /// v5's entry point for a custom follow control: runs `toggle` only if no toggle
    /// for this thread is in flight or too recent, and releases the slot when
    /// `toggle` calls its completion.
    ///
    /// The guard is the one ``toggle(_:currentlySubscribed:)`` uses — Android's
    /// rule, 400 ms from the last start and one in flight per thread — so a custom
    /// control and the Kit's own cannot race.
    ///
    /// - Returns: `false` when the toggle was refused, so the caller can skip its
    ///   own work.
    @MainActor
    @discardableResult
    public static func withToggleSlot(parentMessageId: Int,
                                      _ toggle: (@escaping () -> Void) -> Void) -> Bool {
        let engine = CometChatThreadSubscription.engine
        guard engine.beginToggle(parentMessageId) else { return false }
        // Guarded so a caller that signals completion twice cannot open a second slot.
        var released = false
        toggle {
            guard !released else { return }
            released = true
            engine.endToggle(parentMessageId)
        }
        return true
    }
}

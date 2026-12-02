import Foundation
import CometChatSDK

// The bell's tap (Compose `CometChatThreadHeader.kt:472-495`; Kotlin `:445-470`). Everything but the
// outcome is the utility's: the root id, the 400 ms debounce and the in-flight lock, the optimistic
// publish and the revert, the server call. The bell's icon flips only through the thread-events
// consumer — there is no local flip and no in-flight visual (android-bugs.md TH-A17).

extension CometChatThreadHeaderStore {

    /// Flips this thread's subscription. Success: the "in this thread" toast (always — the list picks
    /// the `…_no_replies` copy for a root, the header never does: TH-A14) and
    /// ``onSubscriptionToggle``; failure: the failed toast and no callback; a refused tap (inside
    /// 400 ms, or one in flight): nothing at all.
    public func toggleThreadSubscription() {
        guard !isSeeded, let parent, state.isSubscriptionAvailable else { return }
        let currentlySubscribed = state.threadSubscribed
        let utility = threadSubscription
        launch { [weak self] in
            guard let result = await utility.toggle(parent, currentlySubscribed: currentlySubscribed) else { return }
            guard let self else { return }
            switch result {
            case .success(_, let subscribed):
                self.showToast(subscribed ? CometChatStrings.threadSubscribedToast
                                          : CometChatStrings.threadUnsubscribedToast)
                self.onSubscriptionToggle?(subscribed)
            case .failure:
                self.showToast(CometChatStrings.threadSubscriptionFailed)
            }
        }
    }
}

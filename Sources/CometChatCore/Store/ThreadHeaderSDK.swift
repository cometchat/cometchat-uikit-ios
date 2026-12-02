import Foundation
import CometChatSDK

/// The SDK calls the thread header's store makes — the three Android's view model reaches for
/// (`CometChatThreadHeaderViewModel.kt`): the logged-in user, the clock, and the one message
/// listener. The shape of the message list's `MessageListSDK`, cut down. The store makes **no SDK
/// request**: the parent is handed in.
///
/// Public in name only, so the store's initialiser can default to ``live``; its members are the
/// Kit's, and tests build their own.
public struct ThreadHeaderSDK {
    /// `CometChat.getLoggedInUser()` — the proxy's and the mapper's "me".
    var loggedInUser: @MainActor () -> User?
    /// `System.currentTimeMillis() / 1000` — a pin / save echo without a stamp (VM `:249-252`).
    var now: @MainActor () -> Date
    /// `CometChat.addMessageListener("\(tag).message", proxy)`; `nil` removes it. **Only** the
    /// message listener — the header registers no other delegate (VM `:286-376`).
    var registerListeners: @MainActor (_ tag: String, _ proxy: SDKEventProxy?) -> Void

    init(loggedInUser: @escaping @MainActor () -> User?, now: @escaping @MainActor () -> Date,
         registerListeners: @escaping @MainActor (_ tag: String, _ proxy: SDKEventProxy?) -> Void) {
        self.loggedInUser = loggedInUser
        self.now = now
        self.registerListeners = registerListeners
    }

    /// The shipping seam.
    public static var live: ThreadHeaderSDK { ThreadHeaderSDK(
        loggedInUser: { CometChat.getLoggedInUser() },
        now: { Date() },
        registerListeners: { tag, proxy in
            if let proxy {
                CometChat.addMessageListener("\(tag).message", proxy)
                CometChatLog.emit(.info, .listeners, "registered 1 SDK listener", [.listenerID(tag), .count(1)])
            } else {
                CometChat.removeMessageListener("\(tag).message")
                CometChatLog.emit(.debug, .listeners, "removed 1 SDK listener", [.listenerID(tag)])
            }
        }) }

    /// Nothing registered, no user, a fixed clock — the seeded store's.
    static var inert: ThreadHeaderSDK { ThreadHeaderSDK(
        loggedInUser: { nil }, now: { Date(timeIntervalSince1970: 0) }, registerListeners: { _, _ in }) }
}

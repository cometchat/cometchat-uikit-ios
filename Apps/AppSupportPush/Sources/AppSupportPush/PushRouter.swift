import Foundation

/// Where a tapped notification asks the app to go.
public enum PushRoute: Equatable, Sendable {
    /// A chat notification: the conversation, and the message it is about — and, for a reply in a
    /// thread, the thread's root, so the app opens the thread rather than the chat (Android's push
    /// sample reads `parentId` the same way, `MainActivity.kt:184-204`).
    case chat(PushChat)
    /// A campaign (engagement) notification: the Notifications tab.
    case notificationsFeed
}

/// A chat notification's ids, lifted off the payload as plain values so they cross actors. The
/// shape matches what a search hit carries, so an app resolves both the same way.
public struct PushChat: Equatable, Sendable {
    public let isGroup: Bool
    /// The group's GUID for a group chat; the receiving user's UID for a one-to-one.
    public let receiverUID: String
    public let senderUID: String?
    public let messageID: Int?
    /// The thread's root when the message is a reply in a thread.
    public let parentID: Int?

    public init(isGroup: Bool, receiverUID: String, senderUID: String?, messageID: Int?, parentID: Int?) {
        self.isGroup = isGroup
        self.receiverUID = receiverUID
        self.senderUID = senderUID
        self.messageID = messageID
        self.parentID = parentID
    }
}

/// The notification taps on their way to the app's home.
///
/// A tap can arrive before there is anywhere to put it — a notification that launched the app from
/// killed, before the session and the home exist. The router holds that one route until a home
/// attaches, then hands it over; there is no waiting on a clock. The latest tap wins.
@MainActor
public final class PushRouter {
    public static let shared = PushRouter()

    private var handler: ((PushRoute) -> Void)?
    private var pending: PushRoute?

    public init() {}

    /// A tap. Delivered at once to the attached home, else kept for the next one.
    public func open(_ route: PushRoute) {
        if let handler {
            handler(route)
        } else {
            pending = route
        }
    }

    /// A home becomes the one that opens routes, and takes the route that was waiting for it.
    public func attach(_ handler: @escaping (PushRoute) -> Void) {
        self.handler = handler
        if let route = pending {
            pending = nil
            handler(route)
        }
    }

    /// The home went away (a sign-out, a toolkit's teardown): taps wait for the next one.
    public func detach() {
        handler = nil
    }
}

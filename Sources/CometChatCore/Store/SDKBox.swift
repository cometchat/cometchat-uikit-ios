import Foundation

/// Ferries a non-`Sendable` SDK object from a callback queue to the main actor.
///
/// Needed because SDK model types are plain classes with no `Sendable`
/// conformance, while everything above this layer is `@MainActor`. Swift 6
/// rejects the hand-off without an explicit bridge, and an explicit bridge is
/// better than making the whole store non-isolated.
///
/// **The safety argument**, since `@unchecked` means the compiler is taking our
/// word for it: the SDK builds these objects for one callback and does not
/// retain or mutate them afterwards, and we only ever *read* the payload once it
/// reaches the main actor. Nothing else holds a reference at hand-off time, so
/// there is no concurrent access to race with.
///
/// Do not use this to share a long-lived mutable SDK object between actors —
/// that argument would not hold.
///
/// **Public** since Saved Messages (savedmessages/CometChatCore.md §3.4): the shared
/// ``PinSaveSDK`` seam and ``PinnedSavedPagingLoader`` hand the server's message back across the
/// actor boundary in one, so the Pinned Messages store can use them too. Its one property is the
/// whole surface.
public struct SDKBox<T>: @unchecked Sendable {
    public let value: T
    public init(_ value: T) { self.value = value }
}

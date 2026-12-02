import Foundation

/// The lifecycle of one AI assistant run inside ``CometChatAIStreamService`` —
/// Android's `StreamingState` (`core/domain/model/StreamingState.kt`).
///
/// The service never writes ``idle``: a run it has not seen is simply absent from
/// ``CometChatAIStreamService/streamingStates``, as on Android.
public enum StreamingState: Equatable, Sendable {

    /// No active streaming session for this run — Android's `Idle`.
    case idle

    /// Events are being received and dispatched for this run — Android's `Streaming`.
    case streaming

    /// Every event for this run was dispatched and the run finished — Android's `Completed`.
    case completed

    /// The run was interrupted, for example by a disconnection — Android's
    /// `Interrupted(error)`. The error is Android's `CometChatException`, as the Kit's
    /// ``CometChatError``.
    case interrupted(CometChatError)
}

/// The WebSocket state as ``CometChatAIStreamService`` tracks it — Android's
/// `ConnectionState` (`core/domain/model/ConnectionState.kt`).
public enum ConnectionState: Equatable, Sendable {
    /// The connection is up.
    case connected
    /// The connection is being established.
    case connecting
    /// The connection was lost.
    case disconnected
    /// The connection failed.
    case error
}

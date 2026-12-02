import Foundation
import CometChatSDK

/// The flag-message dialog's data seam (report/CometChatCore.md §3.4) — public, as
/// `StickerRepository` is, so a host can inject a fake.
public protocol FlagMessageRepository: Sendable {
    /// The app's flag reasons — `CometChat.getFlagReasons`.
    func fetchReasons() async throws -> [FlagReasonItem]
    /// Flags `messageID` for `reasonID` with `remark` — `CometChat.flagMessage`.
    func flagMessage(_ messageID: Int, reasonID: String, remark: String) async throws
}

/// The SDK-backed repository.
///
/// Both calls cross through `nonisolated static` bridges that resume once: SDK callbacks
/// arrive on a background queue, and a continuation inside a `@MainActor` type traps in
/// libdispatch (traps.md). The flag goes through `MessageListRepositoryImpl.flag` — the one SDK
/// call site the list already uses (RP-D9); there is no second `FlagDetail` construction.
public struct SDKFlagMessageRepository: FlagMessageRepository {

    /// Creates the repository.
    public init() {}

    /// `CometChat.getFlagReasons`, mapped to values inside the bridge.
    public func fetchReasons() async throws -> [FlagReasonItem] {
        try await Self.reasons()
    }

    /// `MessageListRepositoryImpl.flag` — the list's own bridge.
    public func flagMessage(_ messageID: Int, reasonID: String, remark: String) async throws {
        try await MessageListRepositoryImpl.flag(messageID, reason: reasonID, remark: remark)
    }

    nonisolated static func reasons() async throws -> [FlagReasonItem] {
        try await withCheckedThrowingContinuation { continuation in
            let resumed = ResumeOnce()
            CometChat.getFlagReasons(onSuccess: { reasons in
                let items = reasons.map(FlagReasonItem.init)
                resumed.once { continuation.resume(returning: items) }
            }, onError: { error in
                resumed.once { continuation.resume(throwing: CometChatError(error)) }
            })
        }
    }
}

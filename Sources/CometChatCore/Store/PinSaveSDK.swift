import Foundation
import CometChatSDK

/// The four pin / save SDK calls behind one `nonisolated` bridge — shared by the message list,
/// the Saved Messages store and (later) the Pinned Messages store (savedmessages/plan.md §7;
/// CometChatCore.md §3.4).
///
/// Promoted from `MessageListPinSaveSDK.livePerform`. Saved Messages needs the returned message: a
/// successful unsave puts the **server's** message on the bus (Android VM `:177`); the list applies
/// it as the echo Android's SDK emits locally (`MessageListStore+PinSave.swift`).
public enum PinSaveSDK {

    /// `pinMessage` / `unpinMessage` / `saveMessage` / `unsaveMessage` on `messageID`.
    ///
    /// `nonisolated`: the SDK calls back on its own queue, and a main-actor continuation there
    /// traps (traps.md). The failure is classified there, so only `Sendable` values cross; the
    /// server's message crosses in an ``SDKBox``. Any other option answers `.other(code: nil)`.
    public nonisolated static func perform(_ optionID: MessageOptionID, messageID: Int) async
        -> Result<SDKBox<BaseMessage>, PinSaveUtils.Failure> {
        await withCheckedContinuation { continuation in
            let resumed = ResumeOnce()
            let onSuccess: (BaseMessage) -> Void = { message in
                let boxed = SDKBox(message)
                resumed.once { continuation.resume(returning: .success(boxed)) }
            }
            let onError: (CometChatException) -> Void = { error in
                let failure = PinSaveUtils.classifyFailure(error)
                resumed.once { continuation.resume(returning: .failure(failure)) }
            }
            switch optionID {
            case .pin: CometChat.pinMessage(messageId: messageID, onSuccess: onSuccess, onError: onError)
            case .unpin: CometChat.unpinMessage(messageId: messageID, onSuccess: onSuccess, onError: onError)
            case .save: CometChat.saveMessage(messageId: messageID, onSuccess: onSuccess, onError: onError)
            case .unsave: CometChat.unsaveMessage(messageId: messageID, onSuccess: onSuccess, onError: onError)
            default: resumed.once { continuation.resume(returning: .failure(.other(code: nil))) }
            }
        }
    }
}

/// `Result` needs its failure to be an `Error`: the classified failure is what ``PinSaveSDK``
/// answers with, so it conforms (savedmessages/CometChatCore.md §3.4).
extension PinSaveUtils.Failure: Error {}

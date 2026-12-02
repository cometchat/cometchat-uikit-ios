import Foundation
import CometChatSDK

/// Chat SDK `Call` values for calls placed through the Calls SDK, which reports a session and
/// no `Call` (plans/ios-uikit-v6-calls/CometChatCore.md §3.6).
///
/// Built through the Chat SDK's public parser because `Call(receiverId:callType:receiverType:)`
/// is deprecated — v5's `CallUtils.makeCall` on `feat/ringing-v2`. Chat SDK only; no Calls SDK.
/// `package` for the UIKit call screen, whose v5 `setOnCallEnded` hands over a `Call` even for a
/// session it was opened with by id.
package enum CallMessageFactory {

    /// A call to `receiverUID`. `messageID` 0 means "no message yet", as the deprecated
    /// initialiser produced; the parser rejects 0, so 1 is parsed and 0 set after.
    package static func call(receiverUID: String, kind: CallKind, messageID: Int = 0) -> Call? {
        let json: [String: Any] = [
            "id": String(messageID == 0 ? 1 : messageID),
            "category": "call",
            "type": kind == .video ? "video" : "audio",
            "receiverType": "user",
            "receiver": receiverUID,
        ]
        guard let call = CometChat.processMessage(json).0 as? Call else { return nil }
        call.id = messageID
        return call
    }

    /// The call a `PlacedCall` describes, as `CometChat.initiateCall` would have returned it:
    /// the session, `initiated`, the logged-in user as **sender** and initiator, sent and
    /// initiated on the caller's clock (seconds, as both SDKs count it).
    ///
    /// The sender matters: the message list adds a 1:1 message only when it is from the chat's
    /// user, or from the logged-in user to them (`isMessageForCurrentChat`, VM `:3524-3536`).
    /// Without it the `OutgoingCall` row never reached the open chat (ENG-40715).
    static func outgoingCall(_ placed: PlacedCall, receiverUID: String, kind: CallKind,
                             caller: User? = CometChat.getLoggedInUser()) -> Call? {
        guard let call = call(receiverUID: receiverUID, kind: kind,
                              messageID: placed.messageID.flatMap(Int.init) ?? 0) else { return nil }
        call.sessionID = placed.sessionID
        call.callStatus = .initiated
        call.sender = caller
        call.callInitiator = caller
        call.initiatedAt = Double(placed.initiatedAtSeconds)
        call.sentAt = Int(placed.initiatedAtSeconds)
        return call
    }
}

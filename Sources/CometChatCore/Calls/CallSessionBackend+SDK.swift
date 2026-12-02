#if canImport(CometChatCallsSDK)
import Foundation
import UIKit
import CometChatSDK
import CometChatCallsSDK

/// The real SDKs behind the call stores — one of the few files that import the Calls SDK
/// (plans/ios-uikit-v6-calls/CometChatCore.md §6).
///
/// The backend's closures are main-actor; each hands straight over to `CallsSDK`, whose
/// functions are **not** isolated, so the SDK callbacks they create are not either. SDK objects
/// cross that line only in an `SDKBox`.
extension CallSessionBackend {

    static var sdk: CallSessionBackend {
        CallSessionBackend(
            isAvailable: true,
            acceptsSettings: { $0 is SessionSettingsBuilder },
            place: { uid, kind, settings in
                await CallsSDK.place(uid: uid, kind: kind, settings: SDKBox(settings))
            },
            withdraw: { sessionID in
                CallsSDK.leavePrepared(sessionID: sessionID)
                return await CallsSDK.withdraw(sessionID: sessionID)
            },
            join: { sessionID, kind, isPeerCall, settings, container, completion in
                CallsSDK.join(sessionID: sessionID, kind: kind, isPeerCall: isPeerCall,
                              settings: settings, container: container, completion: completion)
            },
            leave: { CallsSDK.leave() },
            subscribe: { handler in
                let proxy = CallSessionListenerProxy(handler)
                CallsSDK.addSessionListeners(proxy)
                return CallSessionSubscription(retaining: proxy) { CallsSDK.removeSessionListeners(proxy) }
            },
            chatSignals: { handler in
                let id = "cometchat.uikit.outgoingCall.\(UUID().uuidString)"
                let proxy = OutgoingChatCallProxy(handler)
                CallsSDK.addChatCallListener(id: id, proxy)
                return CallSessionSubscription(retaining: proxy) { CallsSDK.removeChatCallListener(id: id) }
            })
    }
}

/// The SDK calls themselves, never actor-isolated.
enum CallsSDK {

    static func place(uid: String, kind: CallKind, settings: SDKBox<Any?>) async
        -> Result<PlacedCall, CometChatError> {
        let options = InitiateCallOptions()
        options.type = kind == .video ? CallSessionType.video : CallSessionType.audio
        options.receiverType = CallReceiverType.user
        options.sessionSettings = CallSessionSettings.make(kind: kind, isPeerCall: true,
                                                           custom: settings.value)
        return await awaitCallback(timeout: .seconds(30),
                                   fallback: .failure(.callsTimeout("initiateCall"))) { resume in
            CometChatCalls.initiateCall(receiver: uid, options: options, onSuccess: { initiated in
                resume(.success(PlacedCall(sessionID: initiated.sessionId,
                                           initiatedAtSeconds: initiated.initiatedAt,
                                           messageID: initiated.messageId)))
            }, onError: { error in
                resume(.failure(CometChatError(callsException: error)))
            })
        }
    }

    /// Leaves the live session when it is `sessionID`'s — the prepare `initiateCall` started —
    /// as the Calls SDK's own `endCall` does first (`CallSession.leaveIfRejected`). A live
    /// session for any other call is left alone.
    static func leavePrepared(sessionID: String) {
        guard let live = CometChatCalls.getActiveSession(), live.sessionId == sessionID else { return }
        live.leave()
    }

    /// Sets the call `cancelled` through the Chat SDK, as Android's outgoing screen does, for
    /// the `Call` the server answers with (ENG-40715). The Calls SDK's `endCall(status:)`
    /// sends the same `PUT /calls/:sessionId` but drops the answer ("its body is not read"),
    /// and the server never echoes a call message to the device that sent it — so the open
    /// chat had no way to see the cancelled call until it was reopened.
    static func withdraw(sessionID: String) async -> SDKBox<Call>? {
        await awaitCallback(timeout: .seconds(12), fallback: nil) { resume in
            CometChat.rejectCall(sessionID: sessionID, status: .cancelled,
                                 onSuccess: { call in resume(call.map(SDKBox.init)) },
                                 onError: { _ in resume(nil) })
        }
    }

    /// Synchronous, and called on the main thread: `joinSession` takes a `UIView`.
    static func join(sessionID: String, kind: CallKind, isPeerCall: Bool, settings: Any?,
                     container: UIView,
                     completion: @escaping @Sendable (Result<Void, CometChatError>) -> Void) {
        CometChatCalls.joinSession(
            sessionID: sessionID,
            callSetting: CallSessionSettings.make(kind: kind, isPeerCall: isPeerCall, custom: settings),
            container: container,
            onSuccess: { _ in completion(.success(())) },
            onError: { error in completion(.failure(CometChatError(callsException: error))) })
    }

    static func leave() { CallSession.shared.leave() }

    static func addSessionListeners(_ proxy: CallSessionListenerProxy) {
        CallSession.shared.addSessionStatusListener(proxy)
        CallSession.shared.addParticipantEventListener(proxy)
        CallSession.shared.addButtonClickListener(proxy)
    }

    static func removeSessionListeners(_ proxy: CallSessionListenerProxy) {
        CallSession.shared.removeSessionStatusListener(proxy)
        CallSession.shared.removeParticipantEventListener(proxy)
        CallSession.shared.removeButtonClickListener(proxy)
    }

    static func addChatCallListener(id: String, _ proxy: OutgoingChatCallProxy) {
        CometChat.addCallListener(id, proxy)
    }

    static func removeChatCallListener(id: String) {
        CometChat.removeCallListener(id)
    }
}

/// The Kit's default session settings, or the caller's own builder.
enum CallSessionSettings {
    /// A voice call starts with the camera off and the earpiece, a video call with the
    /// speaker — v5's defaults (`CallingDefaultBuilder.sessionSettingsBuilder` on
    /// `feat/ringing-v2`). The caller's builder is built, never changed (ledger CA44).
    static func make(kind: CallKind, isPeerCall: Bool, custom: Any?) -> SessionSettingsBuilder.SessionSettings {
        if let builder = custom as? SessionSettingsBuilder { return builder.build() }
        return SessionSettingsBuilder()
            .setSessionType(kind == .video ? .video : .voice)
            .startVideoPaused(kind == .voice)
            .setAudioMode(kind == .video ? .speaker : .earpiece)
            .setPeerCall(isPeerCall)
            .build()
    }
}

/// The Calls SDK's three listener protocols, as `CallSessionEvent`s on the main actor.
/// A plain `NSObject` (the `SDKEventProxy` shape): the SDK holds it weakly and calls it off
/// the main thread, so it carries nothing but the handler.
final class CallSessionListenerProxy: NSObject, SessionStatusListener,
                                      ParticipantEventListener, ButtonClickListener,
                                      @unchecked Sendable {
    private let handler: @MainActor (CallSessionEvent) -> Void

    init(_ handler: @escaping @MainActor (CallSessionEvent) -> Void) { self.handler = handler }

    /// One main-queue hop per event, in arrival order — `DispatchQueue.main` is FIFO, where
    /// separate `Task`s would not be.
    private func deliver(_ event: CallSessionEvent) {
        let handler = self.handler
        DispatchQueue.main.async { MainActor.assumeIsolated { handler(event) } }
    }

    func onSessionJoined() { deliver(.sessionJoined) }
    func onSessionLeft() { deliver(.sessionLeft) }
    func onConnectionClosed() { deliver(.connectionClosed) }
    func onSessionTimedOut() { deliver(.sessionTimedOut) }
    func onParticipantConnected(participant: Participant) { deliver(.participantConnected(uid: participant.uid)) }
    func onParticipantJoined(participant: Participant) { deliver(.participantJoined(uid: participant.uid)) }
    func onParticipantLeft(participant: Participant) { deliver(.participantLeft(uid: participant.uid)) }
    func onLeaveSessionButtonClicked() { deliver(.leaveButtonPressed) }
}

/// The Chat SDK's outgoing-call callbacks, for the sessions the Calls SDK placed.
final class OutgoingChatCallProxy: NSObject, CometChatCallDelegate, @unchecked Sendable {
    private let handler: @MainActor (ChatCallSignal) -> Void

    init(_ handler: @escaping @MainActor (ChatCallSignal) -> Void) { self.handler = handler }

    private func deliver(_ signal: ChatCallSignal) {
        let handler = self.handler
        DispatchQueue.main.async { MainActor.assumeIsolated { handler(signal) } }
    }

    @objc func onOutgoingCallAccepted(acceptedCall: Call?, error: CometChatException?) {
        if let id = acceptedCall?.sessionID { deliver(.accepted(sessionID: id)) }
    }
    @objc func onOutgoingCallRejected(rejectedCall: Call?, error: CometChatException?) {
        if let id = rejectedCall?.sessionID { deliver(.rejected(sessionID: id)) }
    }
}

/// Places a 1:1 call through the Calls SDK and hands it back as a Chat SDK `Call`, so the
/// call buttons' event and the Kit bus keep their payload (plan D5; v5's `CallPlacer` on
/// `feat/ringing-v2`).
enum CallPlacer {
    static func place(uid: String, kind: CallKind) async -> Result<SDKBox<Call>, CometChatError> {
        switch await CallsSDK.place(uid: uid, kind: kind, settings: SDKBox(nil)) {
        case .success(let placed):
            guard let call = CallMessageFactory.outgoingCall(placed, receiverUID: uid, kind: kind) else {
                return .failure(CometChatError(code: "CALL_MESSAGE",
                                               message: "The placed call could not be described"))
            }
            return .success(SDKBox(call))
        case .failure(let error):
            return .failure(error)
        }
    }
}
#endif

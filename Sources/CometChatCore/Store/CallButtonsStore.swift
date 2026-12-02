import Foundation
import Observation
import CometChatSDK

/// What the call buttons report — Android's `CallButtonsEvent`, with its SDK payloads.
public enum CallButtonsEvent {
    /// A 1:1 call was started. Android then opens the outgoing-call screen unless
    /// the host takes it through `onCallInitiated`.
    case callInitiated(Call)
    /// A group call's meeting message was sent. Android then opens the conference
    /// screen unless the host takes it through `onStartDirectCall`.
    case startDirectCall(BaseMessage)
    /// A call was rejected, cancelled or ended.
    case callRejected(Call)
}

/// L2 — starts calls for the call buttons. Android's
/// `CometChatCallButtonsViewModel` (`chatuikit-core/.../viewmodel/` on dev-v6):
///
/// * **1:1** — the Chat SDK's `initiateCall`; on success the state returns to idle,
///   `.callInitiated` is reported and `OutgoingCall` goes out on the Kit bus (`:120-131`).
/// * **Group** — a `meeting` custom message sent through
///   `CometChatSession.sendCustomMessage`: data `callType` and `sessionID` (the group
///   id), metadata `incrementUnreadCount` and `pushNotification`, updating the
///   conversation (`CallButtonsDataSourceImpl.kt:75-92`); `.startDirectCall` reports it.
/// * **No subject** is `INVALID_RECEIVER` (`:112-120`).
/// * **A call already up** is `ACTIVE_CALL`, with Android's words (`InitiateUserCallUseCase.kt:21-29`,
///   `StartGroupCallUseCase.kt:21-29`). Busy is Android's three sources in iOS terms: the Chat
///   SDK's active call, and the Kit's call placing, ringing, joining or in progress — where
///   Android asks its calling extension and its meeting flag.
/// * **Copied quirks:** a failure leaves the state at `.error` — it does not return
///   to idle (`:138`, `:155`) — and nothing stops a second tap while a call is
///   initiating (`:105-107`).
/// * **Listeners** — SDK rejected / cancelled / ended calls and the Kit bus's
///   `callRejected` / `callEnded` all report `.callRejected` (`:161-218`).
///
/// One deviation (plan §1.0, deviation 2): listeners are removed when the store is
/// released. Public, as Android's view model is (plan D13).
@MainActor
@Observable
public final class CallButtonsStore {

    typealias UserCallStarter = @MainActor (_ uid: String, _ kind: CallKind) async
        -> Result<SDKBox<Call>, CometChatError>
    typealias GroupCallStarter = @MainActor (_ guid: String, _ kind: CallKind) async
        -> Result<SDKBox<CustomMessage>, CometChatError>
    typealias BusyCheck = @MainActor () -> Bool

    // MARK: - Published state

    public private(set) var state: CallButtonsState = .idle
    public private(set) var user: CometChatSDK.User?
    public private(set) var group: CometChatSDK.Group?

    /// Android's `events` flow.
    public var onEvent: ((CallButtonsEvent) -> Void)?
    /// Android's `errorEvent` flow.
    public var onError: ((CometChatError) -> Void)?

    // MARK: - Internals

    private let listenerID: String
    private let events: CometChatEvents
    private let startUserCall: UserCallStarter
    private let startGroupCall: GroupCallStarter
    /// Whether a call is already up (CB-1). A `var` so a toolkit's tests can make a store busy.
    @ObservationIgnored var isBusy: BusyCheck
    private let busSubscriptions = TaskBag()
    private var proxy: CallListenerProxy?
    /// A `let`, so the nonisolated `deinit` can read it.
    private let isSeeded: Bool

    /// - Parameters:
    ///   - listenerID: must be unique per live store. Defaults to a fresh UUID.
    ///   - events: the Kit event bus to emit on and listen to.
    public convenience init(listenerID: String = "cometchat.uikit.callButtons.\(UUID().uuidString)",
                            events: CometChatEvents = .shared) {
        self.init(listenerID: listenerID, events: events,
                  startUserCall: { uid, kind in
                      // With the Calls SDK, a 1:1 call is placed through it, so its session is
                      // prepared while the callee rings and the callee's answer can be seen
                      // (plans/ios-uikit-v6-calls/plan.md D5). Without it, the Chat SDK, as
                      // Android does.
                      #if canImport(CometChatCallsSDK)
                      await CallPlacer.place(uid: uid, kind: kind)
                      #else
                      await CallButtonsStore.initiateUserCall(uid: uid, kind: kind)
                      #endif
                  },
                  startGroupCall: { await CallButtonsStore.sendMeetingMessage(guid: $0, kind: $1) },
                  isBusy: { CallCoordinator.shared.hasLiveCall || CometChat.getActiveCall() != nil })
    }

    /// The SDK calls, injectable — Android's use cases. For tests.
    init(listenerID: String, events: CometChatEvents,
                startUserCall: @escaping UserCallStarter,
                startGroupCall: @escaping GroupCallStarter,
                isBusy: @escaping BusyCheck = { false }) {
        self.listenerID = listenerID
        self.events = events
        self.startUserCall = startUserCall
        self.startGroupCall = startGroupCall
        self.isBusy = isBusy
        self.isSeeded = false
    }

    /// A store pinned to a fixed state: it starts no call and registers nothing.
    public init(seeded state: CallButtonsState) {
        self.listenerID = "cometchat.uikit.callButtons.seeded"
        self.events = CometChatEvents()
        self.startUserCall = { _, _ in .failure(.unknown) }
        self.startGroupCall = { _, _ in .failure(.unknown) }
        self.isBusy = { false }
        self.state = state
        self.isSeeded = true
    }

    deinit {
        // Deviation 2. `busSubscriptions` cancels its tasks as it goes.
        guard !isSeeded else { return }
        CometChat.removeCallListener("\(listenerID).call")
    }

    // MARK: - Subject

    /// Android's `setUser`: the group goes.
    public func set(user: CometChatSDK.User) {
        self.user = user
        self.group = nil
    }

    /// Android's `setGroup`: the user goes.
    public func set(group: CometChatSDK.Group) {
        self.group = group
        self.user = nil
    }

    // MARK: - Lifecycle

    /// Registers the listeners Android's view model adds in `init`. Idempotent.
    public func start() {
        guard !isSeeded, proxy == nil else { return }
        let proxy = CallListenerProxy()
        proxy.onRejected = { [weak self] boxed in
            Task { @MainActor in self?.onEvent?(.callRejected(boxed.value)) }
        }
        self.proxy = proxy
        CometChat.addCallListener("\(listenerID).call", proxy)
        subscribeToKitEvents()
    }

    func subscribeToKitEvents() {
        let callEvents = events.callEvents
        busSubscriptions.add(Task { [weak self] in
            for await event in callEvents {
                switch event {
                case .callRejected(let call), .callEnded(let call):
                    self?.onEvent?(.callRejected(call))
                case .outgoingCall, .callAccepted:
                    break
                }
            }
        })
    }

    // MARK: - Calling

    /// Android's `initiateCall` — no guard against a call already initiating.
    public func initiateCall(_ kind: CallKind) {
        guard !isSeeded else { return }
        state = .initiating
        if let user, let uid = user.uid {
            guard !isBusy() else { return fail(Self.activeCallError(group: false)) }
            Task { await initiateUserCall(uid: uid, kind: kind) }
        } else if let group {
            guard !isBusy() else { return fail(Self.activeCallError(group: true)) }
            Task { await initiateGroupCall(guid: group.guid, kind: kind) }
        } else {
            fail(CometChatError(code: "INVALID_RECEIVER", message: "No user or group set"))
        }
    }

    private func initiateUserCall(uid: String, kind: CallKind) async {
        switch await startUserCall(uid, kind) {
        case .success(let boxed):
            // The Calls SDK's placement names no receiver object; the outgoing screen needs
            // one for the callee's name and avatar.
            if boxed.value.receiver == nil, let user { boxed.value.receiver = user }
            state = .idle
            onEvent?(.callInitiated(boxed.value))
            events.emitCallEvent(.outgoingCall(call: boxed.value))
        case .failure(let error):
            fail(error)
        }
    }

    private func initiateGroupCall(guid: String, kind: CallKind) async {
        switch await startGroupCall(guid, kind) {
        case .success(let boxed):
            state = .idle
            onEvent?(.startDirectCall(boxed.value))
        case .failure(let error):
            fail(error)
        }
    }

    /// Android's refusal, word for word: the user call's and the group call's messages differ.
    static func activeCallError(group: Bool) -> CometChatError {
        CometChatError(code: "ACTIVE_CALL",
                       message: group ? "Cannot start call while another call is active"
                                      : "Cannot initiate call while another call is active")
    }

    /// Sticky, as Android's is: nothing returns the state to idle but a success.
    private func fail(_ error: CometChatError) {
        state = .error(error)
        onError?(error)
    }
}

// MARK: - SDK bridges

extension CallKind {
    /// The Chat SDK's call type.
    var sdkCallType: CometChat.CallType { self == .voice ? .audio : .video }
    /// The meeting message's `callType` — Android's `CALL_TYPE_AUDIO` / `_VIDEO`.
    var meetingCallType: String { self == .voice ? "audio" : "video" }
}

extension CallButtonsStore {

    /// The meeting message a group call sends (`CallButtonsDataSourceImpl.kt:75-92`),
    /// the same shape v5 sends (`CometChatCallButton.swift:198-203` on master-v5).
    public static func meetingMessage(guid: String, kind: CallKind) -> CustomMessage {
        let message = CustomMessage(receiverUid: guid, receiverType: .group,
                                    customData: ["callType": kind.meetingCallType, "sessionID": guid],
                                    type: "meeting")
        message.metaData = ["incrementUnreadCount": true, "pushNotification": "meeting"]
        message.updateConversation = true
        return message
    }

    /// `nonisolated` deliberately — see the matching extension on `ConversationsStore`.
    nonisolated static func initiateUserCall(uid: String, kind: CallKind) async
        -> Result<SDKBox<Call>, CometChatError> {
        await withCheckedContinuation { continuation in
            let resumed = ResumeOnce()
            let call = Call(receiverId: uid, callType: kind.sdkCallType, receiverType: .user)
            CometChat.initiateCall(call: call, onSuccess: { initiated in
                resumed.once {
                    if let initiated { continuation.resume(returning: .success(SDKBox(initiated))) }
                    else { continuation.resume(returning: .failure(.unknown)) }
                }
            }, onError: { error in
                resumed.once { continuation.resume(returning: .failure(CometChatError(error))) }
            })
        }
    }

    /// Through the Kit's send function, as Android's `CometChatUIKit.sendCustomMessage`.
    static func sendMeetingMessage(guid: String, kind: CallKind) async
        -> Result<SDKBox<CustomMessage>, CometChatError> {
        do {
            return .success(SDKBox(try await CometChatSession.sendCustomMessage(meetingMessage(guid: guid, kind: kind))))
        } catch let error as CometChatError {
            return .failure(error)
        } catch {
            return .failure(.unknown)
        }
    }
}

/// Adapts the SDK's `@objc` call delegate. Android's view model listens for
/// rejected, cancelled and ended calls only.
final class CallListenerProxy: NSObject, CometChatCallDelegate, @unchecked Sendable {
    var onRejected: (@Sendable (SDKBox<Call>) -> Void)?
    @objc func onOutgoingCallRejected(rejectedCall: Call?, error: CometChatException?) {
        if let rejectedCall { onRejected?(SDKBox(rejectedCall)) }
    }
    @objc func onIncomingCallCancelled(canceledCall: Call?, error: CometChatException?) {
        if let canceledCall { onRejected?(SDKBox(canceledCall)) }
    }
    @objc func onCallEndedMessageReceived(endedCall: Call?, error: CometChatException?) {
        if let endedCall { onRejected?(SDKBox(endedCall)) }
    }
}

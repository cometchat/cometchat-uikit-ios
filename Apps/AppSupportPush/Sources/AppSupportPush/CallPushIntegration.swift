import Foundation
import AppSupport
import CometChatCore
import CometChatPushNotificationsSwift
import CometChatPushNotificationsCalls

// Ringing: a call reaches this device as a VoIP push and rings on CallKit — locked, in the
// background or killed — and the Kit joins it when the user answers. The call half of the push
// glue, as MasterApp/Shared/Push/CallPushIntegration.swift has it (plans/ios-uikit-v6-calls/
// push-wiring.md); PushIntegration.swift starts it, with the chat half beside it.
//
// The CometChat Push SDK owns PushKit, the CallKit provider, the declined / busy / unanswered
// endings, the audio session and `UNUserNotificationCenter.delegate`. This file only connects
// it to the Kit's call hooks in `CometChatCore`:
//
//   didFinishLaunching     `PushIntegration.startIfConfigured()`
//   a login                register the push tokens                     `CallPushObserver`
//   answered on CallKit    the Kit joins at once, before any screen     `PushDelegate`
//   a call is placed       report it outgoing, ringing                  `CallPushObserver`
//   a placed call joins    report it connected                          `CallPushObserver`
//   a meeting joins        report it outgoing, then connected           `CallPushObserver`
//   an answered call joins nothing — CallKit answered it                `CallPushObserver`
//   a call ends            tell whichever of the two did not end it      both
//   before a logout        unregister the push tokens, and finish       `CallPushObserver`
//
// The three reports are the Push SDK guide's "Outgoing calls": `reportOutgoingCall` when the
// call is placed, `reportCallConnected` when the far side picks up, `reportCallEnded` when it
// ends, for any reason — a call cancelled or unanswered before anyone picked up included.
//
// The answered call needs a screen: `.cometChatCallPresenter()` at the SwiftUI root, or
// `CometChatCallPresenter.shared.start()` in UIKit (each master app installs its own).

/// The Push SDK's `overrideClientHost` replaces its whole `{appId}.apiclient-{region}.cometchat.io/v3.0`
/// base, so it takes the host with the API version: `{host}/v3.0`. The Kit's `overrideClientHost`
/// takes Android's `{host}/v3` or the bare host as well, so reduce either to that shape here.
func pushHost(_ host: String?) -> String? {
    guard var value = host?.trimmingCharacters(in: .whitespacesAndNewlines), !value.isEmpty else { return nil }
    for scheme in ["https://", "http://"] where value.lowercased().hasPrefix(scheme) {
        value = String(value.dropFirst(scheme.count))
    }
    while value.hasSuffix("/") { value.removeLast() }
    if let range = value.range(of: #"/v[0-9]+(\.[0-9]+)?$"#, options: .regularExpression) {
        value.removeSubrange(range)
    }
    return value.isEmpty ? nil : value + "/v3.0"
}

/// The Push SDK's delegate — one object for all three products (the calls half is here, the chat
/// half in ChatPushIntegration.swift). A plain `NSObject`, **not** `@MainActor`: the SDK may report
/// a token registration off the main queue. It keeps no mutable state, so it is safe to share.
///
/// `@unchecked Sendable` and the `MainActor.assumeIsolated` in `presentCall` are what the Push SDK's
/// synchronous main-thread `Bool` forces on a Swift 6 app (plans/ios-uikit-v6-calls/push-wiring.md
/// §4, "Swift 6 shape"); the fix belongs in the Push SDK (plans/ios-uikit-v6-sample-apps/status.md,
/// "Push SDK gaps" row 1).
final class PushDelegate: NSObject, CometChatPushNotificationsCallsDelegate, @unchecked Sendable {

    /// Where a tapped notification goes (ChatPushIntegration.swift). A `@MainActor` class, so it
    /// may be held and used from the SDK's queues.
    let router: PushRouter

    init(router: PushRouter) {
        self.router = router
        super.init()
    }

    /// The user answered on CallKit, in any app state. The SDK asks on the main queue and needs
    /// the answer at once, so the Kit's join starts here, before any screen exists: a call
    /// answered on the lock screen connects its audio first, and a presenter shows it on unlock.
    /// `false` would end the call.
    func presentCall(_ call: IncomingCall) -> Bool {
        let answered = AnsweredCall(call)
        trace("[calls] push presentCall:", answered.sessionID, answered.isPeerCall ? "1:1" : "group")
        return MainActor.assumeIsolated {
            CallCoordinator.shared.answeredFromPush(sessionID: answered.sessionID, kind: answered.kind,
                                                    title: answered.title, avatarURL: answered.avatarURL,
                                                    isPeerCall: answered.isPeerCall)
        }
    }

    /// CallKit's end button, or the other side hung up. CallKit already knows; the Kit leaves the
    /// call and its screen comes down. Never `.answered`.
    func callDidEnd(_ call: IncomingCall, reason: CallEndReason) {
        let sessionID = call.sessionId
        trace("[calls] push callDidEnd:", sessionID, "reason", reason.rawValue)
        Task { @MainActor in CallCoordinator.shared.end(sessionID: sessionID) }
    }

    func onPushTokenRegistered(platform: CometChatPushTokenPlatform) {
        trace("push token registered:", platform.rawName)
    }

    /// The quickest sign of a wrong provider id. Automatic registrations report here too.
    func onPushTokenRegistrationFailed(platform: CometChatPushTokenPlatform, error: PNError) {
        trace("push token not registered:", platform.rawName, error.code.name, error.message)
    }
}

/// What the Kit needs from an `IncomingCall` — an `NSObject` — as a `Sendable` value.
private struct AnsweredCall: Sendable {
    let sessionID: String
    let kind: CallKind
    /// The caller's name. A group call's push names the caller, not the group.
    let title: String
    let avatarURL: URL?
    let isPeerCall: Bool

    init(_ call: IncomingCall) {
        sessionID = call.sessionId
        kind = call.isVideo ? .video : .voice
        title = call.callerName
        avatarURL = call.callerAvatarUrl.flatMap(URL.init(string:))
        isPeerCall = call.isPeerCall
    }
}

/// Hears the Kit's session and its calls. The coordinator holds it weakly — rule 1.
@MainActor
final class CallPushObserver: CallLifecycleObserver {

    /// After a login, and at `initialize` for a session restored from an earlier launch. Not
    /// awaited: the login need not wait on a network round trip. The SDK also registers on the
    /// logins it sees itself; this one covers every session the Kit starts.
    func callsSessionDidLogIn() async {
        // `completion:` spelled out: a trailing closure is ambiguous with the Objective-C overload.
        // `@Sendable`, so it is not a main-actor closure the SDK's queue would have to honour.
        CometChatPushNotifications.shared.registerTokens(completion: { @Sendable result in
            if case .failure(let error) = result {
                trace("push tokens not registered:", error.code.name, error.message)
            }
            // Success alone proves nothing: the Push SDK reports it even with no VoIP token cached
            // to send (its guide's warning). The diagnostics say whether one was.
            let diagnostics = CometChatPushNotifications.shared.getDiagnostics()
            let voipCached = diagnostics["token.voip.cached"]
            trace("push tokens registered; VoIP token cached:", voipCached.map { "\($0)" } ?? "unknown")
            // Who the Push SDK thinks is signed in. Empty, it cannot tell this user's own calls from
            // others'.
            let knowsUser = !((diagnostics["deviceUid"] as? String) ?? "").isEmpty
            trace("push SDK knows the signed-in user:", knowsUser)
        })
        // Why a call would not ring here — a missing entitlement, background mode or microphone.
        CometChatPushNotifications.shared.ensureRingReady(completion: { @Sendable result in
            if case .success(let readiness) = result, readiness != .ready {
                trace("calls will not ring:", readiness.name)
            }
        })
    }

    /// Rule 3 — unregister before the logout, and finish. The requests are authorised by the
    /// session being torn down; after it, this device would go on ringing for a user who left.
    /// The Kit's logout waits for this, for at most `CallCoordinator.observerTimeout`.
    func callsSessionWillLogOut() async {
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            CometChatPushNotifications.shared.unregisterTokens(completion: { @Sendable _ in
                continuation.resume()
            })
        }
    }

    /// Rule 2 — CallKit hears of every call but one it answered itself. With the Push SDK's Calls
    /// product linked, call audio starts only when CallKit activates it: a call placed here, or a
    /// meeting, that CallKit is not told about joins silent.
    ///
    /// A call placed here is reported outgoing as soon as it rings, so CallKit shows the ringing
    /// and a call that is never answered still ends there.
    func callDidPlace(_ call: ActiveCall) {
        trace("[calls] kit callDidPlace:", call.sessionID, call.kind)
        reportOutgoing(call)
    }

    /// The far side picked up a call placed here: connected. A meeting is never placed, so it is
    /// reported outgoing and connected at once; CallKit already has a call it answered.
    func callDidJoin(_ call: ActiveCall) {
        trace("[calls] kit callDidJoin:", call.sessionID, call.origin)
        switch call.origin {
        case .outgoing:
            CometChatPushNotificationsCalls.reportCallConnected(sessionId: call.sessionID)
        case .meeting:
            reportOutgoing(call)
            CometChatPushNotificationsCalls.reportCallConnected(sessionId: call.sessionID)
        case .answeredPush:
            break
        }
    }

    /// Every end, answered calls included, and a placed call that ended before anyone answered —
    /// cancelled, unanswered or rejected: the Kit's end button ends CallKit's call too. One that
    /// CallKit ended already is ignored.
    func callDidEnd(_ call: ActiveCall) {
        trace("[calls] kit callDidEnd:", call.sessionID, call.origin)
        CometChatPushNotificationsCalls.reportCallEnded(sessionId: call.sessionID)
    }

    private func reportOutgoing(_ call: ActiveCall) {
        // A call joined by session id alone has no title; CallKit needs a name to show.
        let name = call.title.isEmpty ? "Call" : call.title
        CometChatPushNotificationsCalls.reportOutgoingCall(sessionId: call.sessionID, calleeName: name,
                                                           hasVideo: call.kind == .video)
    }
}

/// The app's call trace: the console, and in a debug build the file that outlives the app.
func trace(_ items: Any...) {
    let line = items.map { "\($0)" }.joined(separator: " ")
    print(line)
    #if DEBUG
    DebugLogFile.append(line)
    #endif
}

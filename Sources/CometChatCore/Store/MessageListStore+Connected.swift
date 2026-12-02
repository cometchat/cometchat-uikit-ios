import Foundation
import CometChatSDK

// What the connected lists do that speaks the SDK or the bus — Compose's `CometChatMessageList`
// (ML, `chatuikit-compose/…/messagelist/ui/CometChatMessageList.kt` at ff3d94b42) and its renderer
// (ICR, `shared/messagebubble/InternalContentRenderer.kt`) do these themselves; here the store does
// them, so both toolkits share one implementation and a test reaches them with no view
// (plan §7 `message-list/connected`; CometChatSwiftUI.md §2).

extension MessageListStore {

    /// The logged-in user's uid — what makes a row outgoing (`CometChat.getLoggedInUser()`, ML `:1185`).
    public var loggedInUserUID: String? { loggedInUID }

    /// The chat's id — Compose's `receiverId`, `user?.uid ?: group?.guid ?: ""` (ML `:1595-1597`).
    public var receiverID: String { user?.uid ?? group?.guid ?? "" }

    /// `ComposeMessage(receiverId, text)` on the bus — what a conversation starter, a smart reply or an
    /// agent's suggested message does when the integrator does not take it (ML `:1695-1701`,
    /// `:1734-1741`, `:2083-2089`). The composer for this chat writes it into its input.
    public func composeMessage(_ text: String) {
        bus.emitUIEvent(.composeMessage(id: receiverID, text: text))
    }

    /// `CardActionClicked(message, actionEvent)` on the bus — Compose's card bubble and the AI
    /// bubble's cards raise it on every action (`CometChatCardBubble.kt:95-103`;
    /// `aiassistantbubble/CometChatAIAssistantBubble.kt:298`, `:366`; android-bugs.md L9). A row
    /// that left between render and tap has no SDK object, and nothing is raised.
    public func cardActionClicked(_ message: ChatMessage, actionEvent: Any) {
        guard let raw = sdkMessage(for: message) else { return }
        bus.emitUIEvent(.cardActionClicked(message: raw, actionEvent: actionEvent))
    }

    /// A tap on a user mention in a text bubble: `OpenChat(user, nil)` on the bus, so the app opens
    /// that user's chat. **Not Android's** — neither Android toolkit ships a default (the formatter's
    /// `onMentionClick` is the integrator's alone). Ashfaq ruled the React UI Kit's behaviour
    /// (GA plan D5, 2026-10-29): `CometChatTextBubble.tsx:369-399` (v7.2.4) finds the user in
    /// `message.getMentionedUsers()` and publishes `ui:open-chat`; mention-all opens nothing
    /// (android-bugs.md L313). A uid the message does not mention, or a row that left between render
    /// and tap, raises nothing.
    package func openChat(forMentionedUID uid: String, in message: ChatMessage) {
        guard let raw = sdkMessage(for: message),
              let user = raw.mentionedUsers.first(where: { javaEquals($0.uid, uid) }) else { return }
        bus.emitUIEvent(.openChat(user: user, group: nil))
    }

    /// A poll vote — Compose's poll bubble's default `onVote`, which the list's renderer leaves in
    /// place (`CometChatPollBubble.kt:115-152`; ICR `:1487-1500`): `callExtension("polls", "POST",
    /// "/v2/vote", {"vote": position, "id": pollId})`. Nothing is reported either way — a failure is
    /// only logged, and the bubble keeps its spinner until new poll data arrives (android-bugs.md L11).
    public func vote(_ vote: PollVote) {
        guard !isSeeded else { return }
        let call = pollVoteCall
        launch { await call(vote) }
    }

    /// A text message's text as Share sends it — ``copyTextFormatters``, else ``textFormatters``
    /// (ML `shareMessage`, `:2570-2585`), with its markdown drawn the way the bubble draws it, so
    /// no `**` or `_` leaves the Kit (ENG-40693; Android shares the markdown); `nil` for any other
    /// message, or one the list does not hold.
    public func shareText(for message: ChatMessage) -> String? {
        sdkMessage(for: message).flatMap(shareableText)
    }

    /// The live vote. `nonisolated`: the SDK answers on its own queue (traps.md).
    nonisolated static func livePollVote(_ vote: PollVote) async {
        let body: [String: Any] = ["vote": vote.position, "id": vote.pollID]
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            let resumed = ResumeOnce()
            CometChat.callExtension(slug: PollVote.extensionSlug, type: .post, endPoint: PollVote.endpoint,
                                    body: body, onSuccess: { _ in
                resumed.once { continuation.resume() }
            }, onError: { _ in
                CometChatLog.emit(.warning, .data, "poll vote failed")
                resumed.once { continuation.resume() }
            })
        }
    }
}

import CometChatSDK
import Foundation

// Replacing a held message (CometChatCore.md §4.2; property P16). A replacement payload is not the
// whole truth about a message: realtime frames omit the viewer's pin / save state,
// `threadSubscribed` and the receipt timestamps. Android carries each forward from the held copy,
// per path, before it swaps the payload in. Pure functions, so the four paths are property-tested.
//
// | Path | pin / save | `threadSubscribed` | receipts | quote | Android |
// |---|---|---|---|---|---|
// | update — edit, reaction result, delete, reconnect action | carried | carried | carried | carried | VM `:2689-2719` |
// | moderation verdict | carried | carried | — | carried | VM `:2792-2812` |
// | send SUCCESS, matched by `muid` | — | — | carried | carried | VM `:4171-4189` |
// | pin / save echo or action — authoritative | **not** carried | carried | carried | carried | VM `:2699-2704` |
//
// The quote is v5's rule, not Android's (`MessageListViewModel.swift:1402-1404`): the iOS SDK's reaction
// result, edit result and edited frame arrive without `quotedMessage` — and without `quotedMessageId`,
// which the SDK reads only off a present quote — so a replaced reply lost its quote until the page was
// fetched again. A message's quote never changes, so the held one fills the gap; a payload that carries
// one keeps its own. It is carried on the SDK object, before mapping, so the row, `sdkMessage(for:)` and
// every bus payload agree.

/// The carry-forward rules, one per column, and the four paths built from them.
enum MessageCarryForward {

    // MARK: - The paths

    /// `updateMessage` → `reconcilePinSaveOnReplace` (VM `:2689-2719`): receipts over subscription
    /// over pin / save.
    static func update(held: ChatMessage?, payload: ChatMessage) -> ChatMessage {
        guard let held, held.id == payload.id else { return payload }
        return receipts(held: held, payload: threadSubscription(held: held, payload: pinSave(held: held, payload: payload)))
    }

    /// `updateModeratedMessage` (VM `:2805-2808`): subscription over pin / save; receipts are not
    /// carried.
    static func moderation(held: ChatMessage, payload: ChatMessage) -> ChatMessage {
        threadSubscription(held: held, payload: pinSave(held: held, payload: payload))
    }

    /// `updateMessageOnSuccess` (VM `:4177-4178`): only the receipts, so a delivered or read receipt
    /// that won the race against the SUCCESS event keeps its tick (ENG-39520).
    static func sendSuccess(held: ChatMessage, payload: ChatMessage) -> ChatMessage {
        receipts(held: held, payload: payload)
    }

    /// `replaceMessageAuthoritative` (VM `:2699-2704`): the payload's pin / save state wins — an unpin
    /// or unsave must clear the indicator — while subscription and receipts are still carried.
    static func authoritative(held: ChatMessage?, payload: ChatMessage) -> ChatMessage {
        guard let held else { return payload }
        return receipts(held: held, payload: threadSubscription(held: held, payload: payload))
    }

    // MARK: - The rules

    /// The quote (v5 `MessageListViewModel.swift:1402-1404`): a payload with no `quotedMessage` takes the
    /// held one, and its id. Like the receipts rule it does not compare ids — its callers matched them, by
    /// id or by `muid`. The iOS SDK has no `clone()`, so the payload — the object about to be held — is
    /// changed in place.
    static func quote(held: BaseMessage, payload: BaseMessage) {
        guard payload !== held, payload.quotedMessage == nil,
              let quoted = held.quotedMessage else { return }
        payload.quotedMessage = quoted
        payload.quotedMessageId = quoted.id
    }

    /// `PinSaveUtils.carryPinSaveForward` (`PinSaveUtils.kt:43-57`): only for the same id; the pinned
    /// state (`pinnedAt` with `pinnedBy`) when held pinned and the payload is not; `savedAt` likewise.
    static func pinSave(held: ChatMessage, payload: ChatMessage) -> ChatMessage {
        guard held.id == payload.id else { return payload }
        let carryPin = held.isPinned && !payload.isPinned
        let carrySave = held.isSaved && !payload.isSaved
        guard carryPin || carrySave else { return payload }
        return payload.replacing {
            if carryPin {
                $0.pinnedAt = held.pinnedAt
                $0.pinnedBy = held.pinnedBy
            }
            if carrySave { $0.savedAt = held.savedAt }
        }
    }

    /// `carryThreadSubscriptionForward` (VM `:2737-2743`): a held `true` survives a payload's
    /// `false`. An unsubscribe never arrives this way — it arrives on the bus (plan D9).
    static func threadSubscription(held: ChatMessage, payload: ChatMessage) -> ChatMessage {
        guard held.threadSubscribed, !payload.threadSubscribed else { return payload }
        return payload.replacing { $0.threadSubscribed = true }
    }

    /// `carryReceiptsForward` (VM `:2759-2770`): each timestamp the payload lacks and the held copy
    /// has. Android does not compare ids here — its callers matched them. The receipt is derived
    /// again from the carried timestamps, as Android's row derives it from the message.
    static func receipts(held: ChatMessage, payload: ChatMessage) -> ChatMessage {
        let needsDelivered = payload.deliveredAt == nil && held.deliveredAt != nil
        let needsRead = payload.readAt == nil && held.readAt != nil
        guard needsDelivered || needsRead else { return payload }
        return payload.replacing {
            if needsDelivered { $0.deliveredAt = held.deliveredAt }
            if needsRead { $0.readAt = held.readAt }
            $0.receipt = rederived($0)
        }
    }

    /// The receipt of a copy whose timestamps changed: hidden stays hidden, failed stays failed,
    /// anything else follows `getReceipt` (``MessageMapper/receiptState(verdict:id:readAt:deliveredAt:sentAt:)``).
    static func rederived(_ f: ChatMessage.Fields) -> ReceiptState? {
        guard let current = f.receipt, current != .failed else { return f.receipt }
        return MessageMapper.receiptState(verdict: f.moderation, id: f.id,
                                          readAt: f.readAt?.timeIntervalSince1970 ?? 0,
                                          deliveredAt: f.deliveredAt?.timeIntervalSince1970 ?? 0,
                                          sentAt: f.sentAt.timeIntervalSince1970)
    }
}

import Foundation
import CometChatSDK

// Pin and save in the list (plan D10; CometChatCore.md §4.3; states 40, 43, 44). Android splits it:
// the options, the confirmation, the SDK calls and the toasts are each toolkit's list
// (`CometChatMessageList.kt:961-973`, `:2206-2248`, `:2512-2561`; the Kotlin list's
// `handlePinSaveAction` / `performPinSaveAction`, `:4060-4143`, the same flow); the echo is the view
// model's (VM `:3494-3510`, `:4563-4610`). Both toolkits take this store, so both halves live here and
// the toolkits present ``MessageListStore/pinSaveConfirmation`` and the list's shared ``MessageListStore/toast``
// (`MessageListStore+Toast.swift`)
// (CometChatSwiftUI.md §2 "menu actions").
//
// **No optimistic update** (`:2507-2511`): a call changes no row until it succeeds. On success the
// server's message is applied as the echo (``applyPinSaveEcho(_:)``): Android's SDK hands the REST result
// to every `MessageListener` itself (`CometChat.java:11391` `localEmitPinSave`, from `pinSaveInternal`
// `:11458-11489`) and the view model applies it there (VM `:4620`, `:4650`); the iOS SDK (4.1.9) only
// answers the call, so the acting device's row waited for a socket frame that need not come. The
// store does the SDK's half here — an SDK-forced difference — with the SDK's suppression of its own
// socket frame (``PinSaveEchoRegistry``, Android's `PinSaveEchoRegistry.java`): registered before the
// call, consumed by the one matching frame, cleared when the call fails. Otherwise the row changes only
// through another device's echo, or a missed pin / save action on reconnect
// (`updateListByActionMessages`). v5 flipped the row on tap and rolled it back on failure; that is not
// carried (surface.md §1).

extension MessageListStore {

    // MARK: - The options (`CometChatMessageList.kt:961-973`)

    /// Pin, Unpin, Save or Unsave chosen from the menu: Pin and Save call the SDK at once; Unpin and
    /// Unsave publish ``pinSaveConfirmation`` first. `false` for any other option. The toolkit still
    /// raises `onMessageOptionClick` afterwards (`:1044-1045`).
    @discardableResult
    public func handlePinSaveOption(_ optionID: MessageOptionID, message: ChatMessage) -> Bool {
        switch optionID {
        case .pin, .save: performPinSaveAction(optionID, message: message)
        case .unpin: pinSaveConfirmation = PinSaveConfirmation(kind: .unpin, message: message)
        case .unsave: pinSaveConfirmation = PinSaveConfirmation(kind: .unsave, message: message)
        default: return false
        }
        return true
    }

    /// The confirmation's action (`onPositiveClick`, `:2242-2245`): the call, then the confirmation
    /// cleared. Pass the confirmation the alert presented — a system alert may clear its binding
    /// before it runs the action; `nil` answers the published one.
    public func confirmPinSave(_ presented: PinSaveConfirmation? = nil) {
        guard let confirmation = presented ?? pinSaveConfirmation else { return }
        performPinSaveAction(confirmation.kind.optionID, message: confirmation.message)
        pinSaveConfirmation = nil
    }

    /// Cancel (`onNegativeClick` / `onDismiss`, `:2246-2247`): cleared, nothing called.
    public func dismissPinSaveConfirmation() {
        pinSaveConfirmation = nil
    }

    /// `performPinSaveAction` (`:2512-2538`): the SDK's `pinMessage` / `unpinMessage` / `saveMessage` /
    /// `unsaveMessage` on the message's id, then a toast — the success copy, or the failure's
    /// (``PinSaveUtils/classifyFailure(_:)``). A success is applied first as the echo Android's SDK
    /// emits locally (see the top of this file); a failure changes no row.
    public func performPinSaveAction(_ optionID: MessageOptionID, message: ChatMessage) {
        guard !isSeeded, let kind = Self.pinSaveEchoKind(optionID) else { return }
        let id = message.id
        let call = pinSaveSDK.perform
        // Before the call: the socket frame can beat the response (`CometChat.java:11464-11469`).
        pinSaveEchoes.register(messageID: id, kind: kind, now: sdk.now())
        launch {
            switch await call(optionID, id) {
            case .success(let response):
                self.applyPinSaveEcho(PinSaveEcho(kind: kind, message: response))
                self.showToast(Self.pinSaveSuccessMessage(optionID))
            case .failure(let failure):
                self.pinSaveEchoes.clear(messageID: id, kind: kind)
                self.showToast(Self.pinSaveErrorMessage(failure))
            }
        }
    }

    /// The echo a successful option produces — `nil` for an option that is not pin / save's.
    static func pinSaveEchoKind(_ optionID: MessageOptionID) -> PinSaveEcho.Kind? {
        switch optionID {
        case .pin: .pinned
        case .unpin: .unpinned
        case .save: .saved
        case .unsave: .unsaved
        default: nil
        }
    }

    /// The success toast (`:2519-2524`) — Unsave for anything that is not the other three, as
    /// Compose's `else`.
    static func pinSaveSuccessMessage(_ optionID: MessageOptionID) -> String {
        switch optionID {
        case .pin: CometChatStrings.messagePinned
        case .unpin: CometChatStrings.messageUnpinned
        case .save: CometChatStrings.messageSaved
        default: CometChatStrings.messageUnsaved
        }
    }

    /// `pinSaveErrorMessage` (`:2545-2561`; Kotlin `:4131-4145`): a limit with its number, or the
    /// number-less copy; the permission copy; the generic copy.
    static func pinSaveErrorMessage(_ failure: PinSaveUtils.Failure) -> String {
        switch failure {
        case .limitReached(.pinnedMessages, let limit):
            limit.map(CometChatStrings.pinLimitReached) ?? CometChatStrings.pinLimitReachedUnknown
        case .limitReached(.savedMessages, let limit):
            limit.map(CometChatStrings.saveLimitReached) ?? CometChatStrings.saveLimitReachedUnknown
        case .permissionDenied:
            CometChatStrings.actionPermissionDenied
        case .other:
            CometChatStrings.pinSaveGenericError
        }
    }

    // MARK: - The echo (VM `:3494-3510`, `:4563-4610`)

    /// `applyPinSaveEcho` with the four listeners' bodies (CometChatCore.md §4.3). The echo — the
    /// SDK's `onMessagePinned` / `Unpinned` / `Saved` / `Unsaved` — may be a partial message, so:
    ///
    /// * **held** (matched by id, which proves it is this chat's): the held copy takes the change —
    ///   pinned: the echo's `pinnedAt`, else now, and `pinnedBy` only when the echo has one;
    ///   unpinned: both cleared; saved: the echo's `savedAt`, else now; unsaved: cleared — and
    ///   replaces the row authoritatively (receipts and subscription carried, pin / save not);
    /// * **not held, this chat**: nothing to replace; the event carries the echo as it came, even
    ///   when it lacks the state it announces (android-bugs.md L192);
    /// * **not held, another chat**: dropped.
    ///
    /// Then the matching `CometChatMessageEvent` on the bus. Every list open on the chat does this, so
    /// two lists put two events on the bus (L191). The list never consumes those four events.
    ///
    /// **The held SDK object takes the change in place.** Android changes a `clone()` of it; the iOS
    /// SDK's `BaseMessage` has no clone, so the event carries the held object itself, as
    /// ``updateReplyCount(parentMessageID:replyMessageID:)`` and ``translateMessage(_:)`` already
    /// change it. The row's value is still a new value.
    func applyPinSaveEcho(_ echo: PinSaveEcho) {
        let payload = echo.message.value
        guard let index = rows.firstIndex(where: { isRow($0, for: payload) }) else {
            guard isMessageForCurrentChat(payload) else { return }
            // Android's `replaceMessageAuthoritative(echo)` matches no row here (VM `:3508`).
            bus.emitMessageEvent(Self.pinSaveEvent(echo.kind, payload))
            return
        }
        let held = rows[index]
        let raw = held.raw
        // `System.currentTimeMillis() / 1000` — whole seconds.
        let now = sdk.now().timeIntervalSince1970.rounded(.down)
        var value = held.message
        switch echo.kind {
        case .pinned:
            raw.pinnedAt = payload.pinnedAt > 0 ? payload.pinnedAt : now
            if !payload.pinnedBy.isEmpty { raw.pinnedBy = payload.pinnedBy }
            value = value.replacing {
                $0.pinnedAt = MessageMapper.date(raw.pinnedAt)
                if !payload.pinnedBy.isEmpty { $0.pinnedBy = payload.pinnedBy }
            }
        case .unpinned:
            raw.pinnedAt = 0
            raw.pinnedBy = ""
            value = value.replacing {
                $0.pinnedAt = nil
                $0.pinnedBy = nil
            }
        case .saved:
            raw.savedAt = payload.savedAt > 0 ? payload.savedAt : now
            value = value.replacing { $0.savedAt = MessageMapper.date(raw.savedAt) }
        case .unsaved:
            raw.savedAt = 0
            value = value.replacing { $0.savedAt = nil }
        }
        let reconciled = MessageCarryForward.authoritative(held: held.message, payload: value)
        replaceFirst(Row(message: reconciled, raw: raw)) { isRow($0, for: raw) }
        bus.emitMessageEvent(Self.pinSaveEvent(echo.kind, raw))
    }

    /// `CometChatMessageEvent.MessagePinned` / `Unpinned` / `Saved` / `Unsaved` (VM `:4576-4608`).
    static func pinSaveEvent(_ kind: PinSaveEcho.Kind, _ message: BaseMessage) -> CometChatMessageEvent {
        switch kind {
        case .pinned: .messagePinned(message: message)
        case .unpinned: .messageUnpinned(message: message)
        case .saved: .messageSaved(message: message)
        case .unsaved: .messageUnsaved(message: message)
        }
    }
}

// MARK: - The SDK calls

/// The four SDK calls behind one seam, so a store test runs with no session. Each answers the
/// server's message — applied as the echo Android's SDK emits locally — or the classified failure.
struct MessageListPinSaveSDK {
    var perform: @MainActor (_ optionID: MessageOptionID, _ messageID: Int) async
        -> Result<SDKBox<BaseMessage>, PinSaveUtils.Failure>

    /// The shared ``PinSaveSDK`` bridge (savedmessages/CometChatCore.md §3.4), `nonisolated` there.
    static var live: MessageListPinSaveSDK {
        MessageListPinSaveSDK(perform: { optionID, id in await PinSaveSDK.perform(optionID, messageID: id) })
    }
}

// MARK: - The SDK's own-frame suppression

/// Android's `PinSaveEchoRegistry` (`chat-sdk-android` `PinSaveEchoRegistry.java`), kept by the list
/// because the iOS SDK has none: one entry per (message, verb) the list applies from the REST result,
/// registered **before** the call, consumed by the single realtime frame that duplicates it, cleared
/// when the call fails, and ignored after `ttl` so a frame that never came cannot mute a later,
/// genuine one.
struct PinSaveEchoRegistry {
    /// `TTL_MS` (15 s).
    static let ttl: TimeInterval = 15

    private var entries: [Key: Date] = [:]

    private struct Key: Hashable {
        let messageID: MessageID
        let kind: PinSaveEcho.Kind
    }

    /// Notes an imminent local apply; prunes expired entries.
    mutating func register(messageID: MessageID, kind: PinSaveEcho.Kind, now: Date) {
        entries = entries.filter { now.timeIntervalSince($0.value) <= Self.ttl }
        entries[Key(messageID: messageID, kind: kind)] = now
    }

    /// Drops a registration that will never be consumed — the call failed.
    mutating func clear(messageID: MessageID, kind: PinSaveEcho.Kind) {
        entries[Key(messageID: messageID, kind: kind)] = nil
    }

    /// `true` when a frame duplicates a local apply and must be dropped. Single-use.
    mutating func consume(messageID: MessageID, kind: PinSaveEcho.Kind, now: Date) -> Bool {
        guard let registered = entries.removeValue(forKey: Key(messageID: messageID, kind: kind)) else {
            return false
        }
        return now.timeIntervalSince(registered) <= Self.ttl
    }
}

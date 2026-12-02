import UIKit
import CometChatSDK
import CometChatCore

// The long press, the option menu and what each option does — the Kotlin toolkit's
// (`…kotlin…/CometChatMessageList.kt:538-575`, `:3954-4330`, `:4420-4530`); the confirmations and
// the store's one-shot events (`:1001-1033`, `:1377-1414`). Behaviour behind every option is the
// shared store's (plan D8-D11); only presentation is here, v5's.

extension CometChatMessageList {

    // MARK: - Opening the menu

    /// The options for `message` — Kotlin's `onMessageLongClick` (`:538-575`): the defaults with the
    /// business rules, minus the `hide…Option` flags, Delete in the error colour; then `set(options:)`
    /// replaces them whole, else a template's `options` (v5), else `set(addOptions:)` is appended —
    /// both unfiltered and uncoloured (android-bugs.md L97, L104).
    func menuOptions(for message: ChatMessage) -> [CometChatMessageOption] {
        let raw = store.sdkMessage(for: message)
        if let override = optionsOverride?(raw) { return override }
        if let template = templates[CometChatMessageTemplate.key(for: message.kind)],
           let own = template.options?(raw, group, hostController) {
            return own
        }
        let error = CometChatUIKitTheme.rgba(theme.error.resolvedColor(with: traitCollection))
        let defaults = MessageOptionsPolicy.default.resolve(message, context: optionContext, hidden: hiddenOptionIDs,
                                                            destructiveColor: error)
        return defaults.map { CometChatMessageOption($0, theme: theme) } + (addOptionsProvider?(raw) ?? [])
    }

    /// What the rules read (Core's `MessageContext`).
    var optionContext: MessageContext {
        let scope: MessageContext.GroupScope
        switch group?.scope {
        case .admin?: scope = .admin
        case .moderator?: scope = .moderator
        default: scope = .participant
        }
        let me = currentUserID()
        return MessageContext(currentUserID: me, isGroup: group != nil, groupScope: scope,
                              isGroupOwner: group.map { $0.owner == me } ?? false, isThreadView: parentMessageId > 0,
                              isPinMessageEnabled: CometChatSession.isPinMessageEnabled(),
                              isSaveMessageEnabled: CometChatSession.isSaveMessageEnabled(),
                              isThreadSubscriptionEnabled: CometChatSession.isThreadSubscriptionEnabled())
    }

    /// The `hide…Option` flags as the ids they hide — Kotlin's visibility map (`:3059-3070`). Mark
    /// unread is hidden unless shown (`markAsUnreadOptionVisible`, `:392`).
    var hiddenOptionIDs: Set<MessageOptionID> {
        MessageOptionsPolicy.hiddenIDs(
            hideReplyInThreadOption: hideReplyInThreadOption, hideThreadSubscriptionOption: hideThreadSubscriptionOption,
            hideReplyOption: hideReplyMessageOption, hideCopyMessageOption: hideCopyMessageOption,
            hideEditMessageOption: hideEditMessageOption, hideDeleteMessageOption: hideDeleteMessageOption,
            hideShareMessageOption: hideShareMessageOption, hideMessagePrivatelyOption: hideMessagePrivatelyOption,
            hideMessageInfoOption: hideMessageInfoOption, hideMarkAsUnreadOption: !showMarkAsUnreadOption,
            hideTranslateMessageOption: hideTranslateMessageOption, hideMessageReactionOption: hideReactionOption,
            hideFlagOption: hideFlagMessageOption)
    }

    /// Kotlin's quick reactions: none for an interactive or disapproved message or with the reaction
    /// option hidden (`:4440-4448`); an empty list shows the popup's own five (L99).
    func quickReactions(for message: ChatMessage) -> [String]? {
        guard MessageOptionsPolicy.showsQuickReactions(for: message, hideMessageReactionOption: hideReactionOption) else {
            return nil
        }
        return quickReactions.isEmpty ? ["😍", "👍🏻", "🔥", "😊", "❤️"] : quickReactions
    }

    /// Opens the menu for a pressed row — only for a sent, undeleted message (`:545-547`), and built
    /// from the list's current copy, so the thread-subscription label is never stale (`:540-544`).
    ///
    /// The menu draws a copy of the row's bubble and hides the row's own bubble and reactions while
    /// the copy is up, as Messages does (ENG-57992): the menu hides them as it appears and shows them
    /// again when its exit has played, whichever way it closes; a row reused meanwhile shows its own
    /// message (``CometChatMessageBubble/setMenuSourceHidden(_:)`` in `prepareForReuse`).
    func openMenu(for pressed: ChatMessage, from cell: CometChatMessageBubble) {
        let message = store.currentMessage(pressed)
        guard MessageOptionsPolicy.isMenuEligible(message), let raw = store.sdkMessage(for: message),
              let presenter = presentingController else { return }
        let anchor = cell.bubbleStackView.convert(cell.bubbleStackView.bounds, to: nil)
        let snapshot = cell.bubbleStackView.snapshotView(afterScreenUpdates: false)
        let popup = MessagePopupViewController(message: raw, options: menuOptions(for: message),
                                               quickReactions: quickReactions(for: message),
                                               addReactionIcon: addReactionIcon, snapshot: snapshot,
                                               anchor: anchor, alignment: cell.alignment, theme: theme)
        popup.onOption = { [weak self] option in self?.select(option, for: message) }
        popup.onReaction = { [weak self] emoji in self?.quickReactionTapped(emoji, on: message) }
        popup.onAddReaction = { [weak self, weak popup] in self?.addReactionTapped(on: message, popup: popup) }
        popup.source = cell
        menu = popup
        presenter.present(popup, animated: true)
        onItemLongClick?(raw, store.messages.firstIndex(where: { $0.id == message.id }) ?? -1)
    }

    /// The menu's add-reaction button — Kotlin's three steps in Kotlin's order (`:4475-4482`; batch
    /// plan §6.1 A2 (d), A8): **(1)** `onEmojiPickerClick` set → it runs, with the popup still up, and
    /// replaces the keyboard (android-bugs.md EK2, EK24); **(2)** otherwise the keyboard is requested;
    /// **(3)** the popup is dismissed — and the requested keyboard is presented in that dismissal's
    /// completion, because iOS presents one modal per presenter and the popup is one (EK-N3).
    func addReactionTapped(on message: ChatMessage, popup: UIViewController?) {
        var showKeyboard = false
        if let onEmojiPickerClick { onEmojiPickerClick() } else { showKeyboard = true }
        let present: () -> Void = { [weak self] in
            if showKeyboard { self?.presentSatellite(.emojiKeyboard(message)) }
        }
        if let popup, popup.presentingViewController != nil {
            dismissPresented(popup, present)
        } else {
            present()
        }
    }

    /// Kotlin's reaction click (`:4452-4461`): the listener, and with none the reaction is added.
    func quickReactionTapped(_ emoji: String, on message: ChatMessage) {
        guard let raw = store.sdkMessage(for: message) else { return }
        onQuickReactionClick?(raw, emoji)
        if onQuickReactionClick == nil { store.addReaction(message, emoji: emoji) }
    }

    // MARK: - An option

    /// Kotlin's `invokeMessageOptionClick` (`:3954-3977`): the store's actions first (copy, edit,
    /// reply, delete, mark unread, translate), the list's otherwise; then **always**
    /// `onMessageOptionClick`. The Kotlin popup builds its rows without the option's own click, so
    /// `onItemClick` never runs (`:4471-4480`; android-bugs.md L210).
    func select(_ option: CometChatMessageOption, for message: ChatMessage) {
        guard let raw = store.sdkMessage(for: message) else { return }
        let id = MessageOptionID(option.id)
        if !store.handleMessageOptionClick(id, message: message) {
            handleLocalOption(id, message: message, raw: raw)
        }
        onMessageOptionClick?(raw, option.id, option.title)
    }

    /// Kotlin `handleLocalMessageOption` (`:3988-4020`).
    func handleLocalOption(_ id: MessageOptionID, message: ChatMessage, raw: BaseMessage) {
        switch id {
        case .replyInThread:
            threadRepliesTapped(raw, kind: message.kind)
        case .threadSubscription:
            store.toggleThreadSubscription(message)
        case .pin, .unpin, .save, .unsave:
            store.handlePinSaveOption(id, message: message)
        case .share:
            share(message, raw: raw)
        case .messagePrivately:
            store.fetchMessageSender(message)
        case .messageInformation:
            // Kotlin `:4308-4320`: the message-information sheet. The popup has gone by now — options
            // run in its dismissal's completion — so the sheet has the host to itself.
            presentSatellite(.messageInformation(raw))
        case .report:
            // Kotlin `showFlagMessageDialog` (KML `:4168-4201`) with v5's presentation (V5L
            // `:2468-2474`): the report dialog, `.overFullScreen` and unanimated, over the host.
            presentSatellite(.flagMessage(raw))
        default:
            break
        }
    }

    /// Kotlin `shareMessage` (`:4145-4260`): the system share sheet with ``shareItems(for:raw:)``.
    /// On a regular width it is a popover, pointing at the shared message (``anchorPopover(_:to:)``).
    func share(_ message: ChatMessage, raw: BaseMessage) {
        let items = shareItems(for: message, raw: raw)
        guard !items.isEmpty, let presenter = presentingController else { return }
        let sheet = UIActivityViewController(activityItems: items, applicationActivities: nil)
        anchorPopover(sheet.popoverPresentationController, to: message)
        presenter.present(sheet, animated: true)
    }

    /// Where a popover from the menu points: the message's bubble while its row is on screen, else
    /// the middle of the list, given in the window's space — on iOS 26 a popover drops the list itself,
    /// or its table, as a source view (it reads back `nil`), while it keeps a cell or the window. v5 handed the share popover the whole list and no rect
    /// (`CometChatMessageList.swift:2799`), so on iPad its arrow sat on the list's corner (WS-13 K1).
    func anchorPopover(_ popover: UIPopoverPresentationController?, to message: ChatMessage) {
        guard let popover else { return }
        let bubble = tableView.visibleCells.lazy
            .compactMap { $0 as? CometChatMessageBubble }
            .first { $0.chatMessage?.id == message.id }?.bubbleStackView
        if let bubble {
            popover.sourceView = bubble
            popover.sourceRect = bubble.bounds
        } else {
            let middle = CGRect(x: bounds.midX, y: bounds.midY, width: 1, height: 1)
            popover.sourceView = window
            popover.sourceRect = window.map { convert(middle, to: $0) } ?? middle
        }
    }

    /// What Share hands the sheet: a text message's text as the store shares it —
    /// ``MessageListStore/shareText(for:)``, its markdown drawn the way the bubble draws it
    /// (ENG-40693) — or a media message's file URL; nothing for anything else.
    func shareItems(for message: ChatMessage, raw: BaseMessage) -> [Any] {
        if raw is TextMessage {
            guard let text = store.shareText(for: message), !text.isEmpty else { return [] }
            return [text]
        }
        if let media = raw as? MediaMessage, let url = URL(string: media.attachment?.fileUrl ?? "") {
            return [url]
        }
        return []
    }

    // MARK: - The store's one-shot events

    func handle(_ event: MessageListStoreEvent) {
        switch event {
        case .scrollToBottom:
            scrollToLastItem()
        case .deleteConfirmationRequest(let message):
            presentDeleteConfirmation(message)
        case .messageSenderFetched(let user):
            onMessagePrivately?(user)
        case .messageDeleted(let message):
            // Kotlin closes the popup when its message is deleted (`:1122-1130`).
            if let menu, menu.message.id == message.id { menu.dismiss(animated: true) }
        case .messageTranslated, .messageRead, .playSound, .removeConversationStarter,
             .removeConversationSummary, .processMessageData:
            break
        }
    }

    /// Kotlin `handleDeleteConfirmationRequest` (`:1377-1414`) as v5's alert: the title and body,
    /// Delete destructive, Cancel; not dismissed by a tap outside (`setCancelable(false)`).
    func presentDeleteConfirmation(_ message: BaseMessage) {
        guard let presenter = presentingController else { return }
        let alert = CometChatAlert.controller(title: CometChatStrings.deleteMessageTitle,
                                              message: CometChatStrings.deleteMessageSubtitle, style: .alert, theme: theme)
        alert.addAction(UIAlertAction(title: CometChatStrings.cancel, style: .cancel))
        alert.addAction(UIAlertAction(title: CometChatStrings.optionDelete, style: .destructive) { [weak self] _ in
            guard let self, let value = self.store.messages.first(where: { $0.id == message.id }) else { return }
            self.store.deleteMessage(value)
        })
        alert.view.accessibilityIdentifier = "cometchat.messageList.deleteConfirmation"
        presenter.present(alert, animated: true)
    }

    /// v5's `PinSaveConfirmation` alert over the store's `pinSaveConfirmation`
    /// (CometChatUIKit.md §4.1): `.alert`, Cancel plus a default-styled confirm, not dismissed by a
    /// tap outside — Kotlin's `setCancelable(false)` (`:4093`).
    func presentPinSaveConfirmation(_ confirmation: PinSaveConfirmation) {
        guard let presenter = presentingController else { return }
        presentedPinSave = confirmation
        let alert = CometChatAlert.controller(title: confirmation.title, message: confirmation.body, style: .alert,
                                              theme: theme)
        alert.addAction(UIAlertAction(title: CometChatStrings.cancel, style: .cancel) { [weak self] _ in
            self?.presentedPinSave = nil
            self?.store.dismissPinSaveConfirmation()
        })
        alert.addAction(UIAlertAction(title: confirmation.confirmTitle, style: .default) { [weak self] _ in
            self?.presentedPinSave = nil
            self?.store.confirmPinSave(confirmation)
        })
        alert.view.accessibilityIdentifier = "cometchat.messageList.pinSaveConfirmation"
        presenter.present(alert, animated: true)
    }
}

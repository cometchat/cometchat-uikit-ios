import SwiftUI
import UIKit
import CometChatCore

// The list's long press, option menu and swipe to reply (plan D5, D11; state 41). What each
// option does — edit, reply, copy, delete, pin, translate… — is the connected list's: this layer
// resolves the menu with Core's `MessageOptionsPolicy`, presents it, and raises
// `onMessageOptionClick` / `onQuickReactionClick`; the swipe raises `onSwipeToReply`.

/// What the menu leaves to do once its cover has gone. A reference held in `@State`, so the value set
/// by the menu's buttons is the one the cover's dismissal reads (traps.md: a binding made in an
/// earlier body sees that body's values).
final class MessageMenuFollowUp {
    /// The message the emoji keyboard was asked for.
    var emojiKeyboardFor: ChatMessage?
    /// The option chosen, and the message it was chosen on.
    var option: (option: MessageOption, message: ChatMessage)?

    /// The pending keyboard request, cleared — it runs once.
    func take() -> ChatMessage? {
        defer { emojiKeyboardFor = nil }
        return emojiKeyboardFor
    }

    /// The pending option, cleared — it runs once.
    func takeOption() -> (option: MessageOption, message: ChatMessage)? {
        defer { option = nil }
        return option
    }
}

/// The row the open menu has lifted: its preview is on screen, so the row itself is hidden — two copies of the
/// bubble, a few points apart, were on screen while the preview travelled to its place (ENG-41365).
///
/// It stays hidden until the menu's cover has gone, not merely until the menu's exit has played: the cover is
/// torn down a moment after, and a row drawn again in between was a second copy of the bubble under the lifted
/// one — plain to see on an image bubble, whose copy decodes on its own (ENG-57991).
///
/// A model of its own, read only by each row's ``MenuSourceHidden``: setting it re-evaluates the one row's
/// modifier, not the list.
@MainActor @Observable
final class MessageMenuSource {
    var hiddenRowID: String?
    /// The row the menu was asked for, from the press until the cover has gone: its frame is followed.
    var trackedRowID: String?
    /// Where that row is now, in global coordinates — the menu anchors to this, not to where the row was
    /// when it was pressed (``MessagePressAnchor/following(row:)``). `nil` until the row reports.
    var rowFrame: CGRect?
    /// Asks the tracked row where it is again. A row's frame is reported when its layout changes, not when
    /// the list only scrolls under it — the keyboard going re-pins the list by scrolling — so the list says
    /// when it has scrolled (``refresh()``) and the row measures afresh.
    private(set) var tick = 0
    /// The keyboard the menu took away, to give back.
    @ObservationIgnored let keyboard = MessageMenuKeyboard()

    /// The press: this row's frame is followed from now on.
    func track(_ rowID: String) {
        guard trackedRowID != rowID else { return }
        rowFrame = nil
        trackedRowID = rowID
    }

    /// The list scrolled: the tracked row, if there is one, reports where it is now.
    func refresh() {
        guard trackedRowID != nil else { return }
        tick &+= 1
    }

    /// The cover has gone (or its message has): the row is drawn again and no longer followed.
    func release() {
        hiddenRowID = nil
        trackedRowID = nil
        rowFrame = nil
    }
}

/// Hides the row the menu lifted, from the eye and from VoiceOver (the menu's preview and its options are
/// what is read meanwhile), and reports where that row is while the menu follows it.
struct MenuSourceHidden: ViewModifier {
    let source: MessageMenuSource
    let rowID: String

    func body(content: Content) -> some View {
        let hidden = source.hiddenRowID == rowID
        let tracked = source.trackedRowID == rowID
        // Only the tracked row reads the tick, so a scroll re-evaluates that one row.
        let tick = tracked ? source.tick : 0
        content
            .opacity(hidden ? 0 : 1)
            .accessibilityHidden(hidden)
            // Only the one row the menu is on reports; every other row's value stays `nil`.
            .onGeometryChange(for: MenuRowReport?.self,
                              of: { tracked ? MenuRowReport(frame: $0.frame(in: .global), tick: tick) : nil }) { report in
                if let report, source.trackedRowID == rowID { source.rowFrame = report.frame }
            }
    }
}

/// What the tracked row reports: its frame, and which asking it answers — a new tick is a new report even
/// where SwiftUI holds the frame unchanged.
struct MenuRowReport: Equatable {
    let frame: CGRect
    let tick: Int
}

/// The keyboard around the menu (ENG-57991). The menu is a modal, and presenting one over a focused input
/// with animations off took the keyboard away in a single frame and brought it back the same way. So the
/// list ends the input's editing itself, before it asks for the menu — the keyboard leaves on the system's
/// curve — and gives the focus back when the cover has gone, on the curve it left with.
///
/// The list knows nothing of the composer, and searches no view tree for it: UIKit says which text input is
/// being edited (`textDidBeginEditingNotification` / `textDidEndEditingNotification`, of a text view or a
/// text field), and this keeps the one that is. A zero-size view in the list's background gives it the
/// list's window (as the composer's `ComposerKeyboardDismisser` finds its own), so an input being edited in
/// another window is left alone.
@MainActor
final class MessageMenuKeyboard: NSObject {
    private(set) weak var view: UIView?
    /// The text input being edited, as UIKit last announced it.
    private(set) weak var editing: UIResponder?
    /// The input the menu took the focus from.
    private(set) weak var input: UIResponder?
    /// The curve the keyboard left on, read off its notification; the usual one until then.
    private(set) var animation = ComposerKeyboardAnimation()
    /// Where the keyboard's notifications come from — the default centre, but for a test's own.
    private let center: NotificationCenter
    private var observer: (any NSObjectProtocol)?
    private var tracksEditing = false

    init(center: NotificationCenter = .default) {
        self.center = center
    }

    /// The list is on screen at `view`: from now on the input being edited is followed.
    func attach(to view: UIView) {
        self.view = view
        guard !tracksEditing else { return }
        tracksEditing = true
        let editingCenter = NotificationCenter.default
        for name in [UITextView.textDidBeginEditingNotification, UITextField.textDidBeginEditingNotification] {
            editingCenter.addObserver(self, selector: #selector(editingBegan(_:)), name: name, object: nil)
        }
        for name in [UITextView.textDidEndEditingNotification, UITextField.textDidEndEditingNotification] {
            editingCenter.addObserver(self, selector: #selector(editingEnded(_:)), name: name, object: nil)
        }
    }

    @objc private func editingBegan(_ notification: Notification) {
        editing = notification.object as? UIResponder
    }

    @objc private func editingEnded(_ notification: Notification) {
        if editing === notification.object as? UIResponder { editing = nil }
    }

    /// The text input holding the focus in the list's window, if one does.
    var focusedInput: UIResponder? {
        guard let window = view?.window, let input = editing as? UIView,
              input.isFirstResponder, input.window === window else { return nil }
        return input
    }

    /// Ends the editing of the focused text input in the list's window. `true` when there was one: the
    /// keyboard is leaving, and the menu waits a run-loop turn for it to start.
    @discardableResult
    func resign() -> Bool {
        guard let focused = focusedInput else {
            input = nil
            return false
        }
        input = focused
        observe()
        focused.resignFirstResponder()
        return true
    }

    /// Gives the focus back to the input it was taken from, if it is still on screen. Once.
    func restore() {
        stopObserving()
        guard let focused = input else { return }
        input = nil
        guard (focused as? UIView)?.window != nil else { return }
        withAnimation(animation.animation) { _ = focused.becomeFirstResponder() }
    }

    private func observe() {
        stopObserving()
        observer = center.addObserver(
            forName: UIResponder.keyboardWillHideNotification, object: nil, queue: .main
        ) { [weak self] note in
            guard let animation = ComposerKeyboardAnimation(note.userInfo) else { return }
            MainActor.assumeIsolated { self?.animation = animation }
        }
    }

    private func stopObserving() {
        if let observer { center.removeObserver(observer) }
        observer = nil
    }

    /// The anchor that tells the keyboard where the list is.
    struct Anchor: UIViewRepresentable {
        let keyboard: MessageMenuKeyboard

        func makeUIView(context: Context) -> UIView {
            let view = UIView(frame: .zero)
            view.isUserInteractionEnabled = false
            view.isAccessibilityElement = false
            keyboard.attach(to: view)
            return view
        }

        func updateUIView(_ uiView: UIView, context: Context) {
            keyboard.attach(to: uiView)
        }
    }
}

/// An open menu: the message as the list held it when pressed, its options, and where it was.
struct MessageMenuRequest: Equatable {
    let message: ChatMessage
    let options: [MessageOption]
    /// `nil`: no quick-reactions bar.
    let quickReactions: [String]?
    let anchor: MessagePressAnchor
    let alignment: MessageAlignment
}

extension CometChatMessageList {

    /// Compose's list default (`CometChatMessageList.kt:668`).
    public static let defaultQuickReactions = ["👍", "❤️", "😂", "😮", "😢", "🙏"]
    /// The popup's own set, used only when the list's is empty (`CometChatMessagePopupMenu.kt:90`, `:192`).
    static let popupFallbackReactions = ["😍", "👍🏻", "🔥", "😊", "❤️"]

    /// What the menu's rules read (Core's `MessageContext`).
    var optionContext: MessageContext {
        MessageContext(currentUserID: currentUserID, isGroup: isGroupConversation, groupScope: groupScope,
                       isGroupOwner: isGroupOwner, isThreadView: isThreadView,
                       isPinMessageEnabled: isPinMessageEnabled, isSaveMessageEnabled: isSaveMessageEnabled,
                       isThreadSubscriptionEnabled: isThreadSubscriptionEnabled)
    }

    var isMessageReactionOptionHidden: Bool {
        hideMessageReactionOption || hiddenElements.contains(.messageReactionOption)
    }

    /// The `hide…Option` flags and their `MessageListElement`s, as the ids they hide.
    var hiddenOptionIDs: Set<MessageOptionID> {
        let e = hiddenElements
        return MessageOptionsPolicy.hiddenIDs(
            hideReplyInThreadOption: hideReplyInThreadOption || e.contains(.replyInThreadOption),
            hideThreadSubscriptionOption: hideThreadSubscriptionOption || e.contains(.threadSubscriptionOption),
            hideReplyOption: hideReplyOption || e.contains(.replyOption),
            hideCopyMessageOption: hideCopyMessageOption || e.contains(.copyMessageOption),
            hideEditMessageOption: hideEditMessageOption || e.contains(.editMessageOption),
            hideDeleteMessageOption: hideDeleteMessageOption || e.contains(.deleteMessageOption),
            hideShareMessageOption: hideShareMessageOption || e.contains(.shareMessageOption),
            hideMessagePrivatelyOption: hideMessagePrivatelyOption || e.contains(.messagePrivatelyOption),
            hideMessageInfoOption: hideMessageInfoOption || e.contains(.messageInfoOption),
            hideMarkAsUnreadOption: hideMarkAsUnreadOption || e.contains(.markAsUnreadOption),
            hideTranslateMessageOption: hideTranslateMessageOption || e.contains(.translateMessageOption),
            hideMessageReactionOption: isMessageReactionOptionHidden,
            hideFlagOption: hideFlagOption || e.contains(.flagOption))
    }

    /// Whether a row has a long press at all: not an action or call row, not an AI assistant's
    /// reply, nothing in an agent chat (Compose `MessageListItem.kt:424-425`). A registered factory
    /// does not change it — the category decides (bubbles.md B2, L15).
    func hasLongPress(_ message: ChatMessage) -> Bool {
        !isAgentChat && !message.kind.isCentred && message.kind.category != MessageKind.aiAssistant.category
    }

    /// Whether a row can be swiped to reply (`CometChatMessageList.kt:804-805`,
    /// `SwipeToReplyModifier.kt:118-128`).
    func canSwipeToReply(_ message: ChatMessage) -> Bool {
        swipeToReplyEnabled && !isAgentChat && policy.swipeToReplyEligible(message)
    }

    /// The list's own copy of a pressed message, matched by id — a row can be drawn from an older
    /// value than the list holds, and the menu's labels must be current (VM `:873-874`).
    func currentMessage(_ message: ChatMessage) -> ChatMessage {
        guard message.id != 0 else { return message }
        return state.entries.lazy.compactMap(\.message).first { $0.id == message.id } ?? message
    }

    /// The menu for a long press, or `nil` for an unsent or deleted message — Compose's
    /// `handleMessageLongClick` (`CometChatMessageList.kt:888-930`) up to showing it.
    func menuRequest(for pressed: ChatMessage, anchor: MessagePressAnchor) -> MessageMenuRequest? {
        let message = currentMessage(pressed)
        guard MessageOptionsPolicy.isMenuEligible(message) else { return nil }
        let look = ResolvedMessagePopupMenuStyle(theme: theme, colorScheme: colorScheme)
        let resolved = optionsPolicy.resolve(message, context: optionContext, hidden: hiddenOptionIDs,
                                             options: options, addOptions: addOptions,
                                             destructiveColor: look.destructiveColor)
        let reactions = MessageOptionsPolicy.showsQuickReactions(
            for: message, hideMessageReactionOption: isMessageReactionOptionHidden)
            ? (quickReactions.isEmpty ? Self.popupFallbackReactions : quickReactions) : nil
        // Compose's preview takes the list's alignment: the leading side for `.leftAligned` (`:2304-2313`).
        let alignment = rowAlignment(message)
        return MessageMenuRequest(message: message, options: resolved, quickReactions: reactions,
                                  anchor: anchor, alignment: alignment)
    }

    /// Opens the menu, then tells the integrator — Compose raises `onMessageLongClick` after
    /// building the sheet, and not at all for a message that gets none (`:896-930`).
    ///
    /// A focused input gives the keyboard up first (``MessageMenuKeyboard``), and the menu comes up on
    /// the next run-loop turn, with the keyboard already on its way out on the system's curve. The row
    /// is followed from the press on, so the menu anchors to where the row is when it is presented and
    /// as the keyboard settles — not to where it was pressed (ENG-57991).
    func openMenu(for pressed: ChatMessage, anchor: MessagePressAnchor) {
        guard let request = menuRequest(for: pressed, anchor: anchor) else { return }
        menuSource.track(MessageListEntry.message(request.message).id)
        if menuSource.keyboard.resign() {
            Task { @MainActor in present(request) }
        } else {
            present(request)
        }
    }

    func present(_ request: MessageMenuRequest) {
        menu = request
        onMessageLongClick?(request.message)
    }

    /// Where the open menu's bubble is: the press's anchor, moved with its row.
    func menuAnchor(_ request: MessageMenuRequest) -> MessagePressAnchor {
        request.anchor.following(row: menuSource.rowFrame)
    }

    /// The menu's add-reaction button was tapped — Kotlin's three steps in Kotlin's order
    /// (`CometChatMessageList.kt:4475-4482`; batch plan §6.1 A2 (d), A8):
    ///
    /// 1. `onEmojiPickerClick` set → it runs, with the menu still up, and **replaces** the keyboard
    ///    (android-bugs.md EK2, EK24);
    /// 2. otherwise the emoji keyboard is requested — `onShowEmojiKeyboard`, raised in the menu's
    ///    dismissal, because iOS presents one modal at a time and the menu is one (EK-N3);
    /// 3. the menu is dismissed.
    ///
    /// Compose's own inline keyboard and its never-raised `onEmojiPickerClick` are not copied (EK1).
    func addReaction(for message: ChatMessage, dismiss: () -> Void) {
        if let onEmojiPickerClick {
            onEmojiPickerClick(message)
        } else {
            menuFollowUp.emojiKeyboardFor = message
        }
        dismiss()
    }

    /// An option was chosen: the menu is dismissed, and the option runs once its cover has gone
    /// (``menuDidDismiss()``) — as the UIKit toolkit's popup does (`MessagePopupViewController.optionTapped`)
    /// and v5's (`MessagePopupViewController.swift:24-33`). iOS presents one modal at a time and the menu
    /// is one: an option that presents — Info's sheet, Share, the delete confirmation, Report — asked
    /// while the cover was up came up over it and went with it. Kotlin invokes the option before it
    /// dismisses (`CometChatMessageList.kt:4517-4526`); Android can stack a sheet over its popup.
    func choose(_ option: MessageOption, of message: ChatMessage, dismiss: () -> Void) {
        menuFollowUp.option = (option, message)
        dismiss()
    }

    /// The menu's cover has gone: the lifted row is drawn again — only now, so it and the menu's copy are
    /// never both on screen (ENG-57991) — the keyboard the menu took comes back, and what the menu asked
    /// for on its way out runs.
    func menuDidDismiss() {
        menuSource.release()
        menuSource.keyboard.restore()
        if let chosen = menuFollowUp.takeOption() { select(chosen.option, of: chosen.message) }
        guard let message = menuFollowUp.take() else { return }
        onShowEmojiKeyboard?(message)
    }

    /// A chosen option: its own handler if it has one, else `onMessageOptionClick` (`:2322-2327`).
    func select(_ option: MessageOption, of message: ChatMessage) {
        if let onClick = option.onClick { onClick() } else { onMessageOptionClick?(message, option) }
    }

    /// Whether the open menu's message has been deleted since — the menu closes, as Compose's
    /// does on the view model's deletion event (`CometChatMessageList.kt:2380-2390`).
    var isMenuMessageDeleted: Bool {
        guard let request = menu else { return false }
        return currentMessage(request.message).isDeleted
    }

    /// The menu is closed — its exit has played. The lifted row stays hidden until the cover itself has
    /// gone (``menuDidDismiss()``).
    func closeMenu() {
        menu = nil
    }

    /// The menu's message is gone: the menu closes with no exit, and its row — a deleted bubble now — is
    /// back at once.
    func closeMenuNow() {
        menuSource.release()
        menu = nil
    }

    func menuPresenter(_ s: ResolvedMessageListStyle) -> some ViewModifier {
        MenuPresentation(
            isPresented: Binding(get: { menu != nil }, set: { if !$0 { closeMenu() } }),
            closeNow: isMenuMessageDeleted,
            onCloseNow: { closeMenuNow() },
            onDismissed: { menuDidDismiss() },
            onPresented: { menuSource.hiddenRowID = menu.map { MessageListEntry.message($0.message).id } },
            itemCount: menu?.quickReactions.map { $0.count + 1 } ?? 0,
            keyboard: menuSource.keyboard,
            menu: { presented, dismiss in
                guard let request = menu else { return AnyView(EmptyView()) }
                return AnyView(
                    MessagePopupMenu(
                        options: request.options, quickReactions: request.quickReactions,
                        anchor: menuAnchor(request), trailing: request.alignment == .outgoing,
                        preview: menuPreview(request, s), presented: presented,
                        onAddReaction: { addReaction(for: request.message, dismiss: dismiss) },
                        onOption: { option in choose(option, of: request.message, dismiss: dismiss) },
                        onReaction: { emoji in
                            onQuickReactionClick?(request.message, emoji)
                            dismiss()
                        },
                        onDismiss: dismiss)
                    .cometChatTheme(theme)
                    .cometChatRenderPath(renderPath)
                    .environment(\.colorScheme, colorScheme))
            })
    }

    /// The pressed row, redrawn for the menu: as the list drew it, with the avatar's place kept
    /// empty — Compose's preview bubble takes no avatar (`CometChatMessageList.kt:2357-2376`).
    func menuPreview(_ request: MessageMenuRequest, _ s: ResolvedMessageListStyle) -> AnyView {
        let m = request.message, alignment = request.alignment, map = factoryMap
        var slots = rowSlots
        slots.leading = { _, _ in
            AnyView(Color.clear.frame(width: MessageRowMetrics.avatarSize, height: MessageRowMetrics.avatarSize))
        }
        return AnyView(
            MessageRow(message: m, alignment: alignment, factory: map.factory(for: m), style: s, slots: slots,
                       showAvatar: !isAvatarHidden && alignment == .incoming && isGroupConversation,
                       showSenderName: alignment != .outgoing && isGroupConversation,
                       maxBubbleWidth: request.anchor.row.width / 1.2, timeText: timeText(for:),
                       timeStampAlignment: timeStampAlignment, social: rowSocial,
                       customFactory: map.isCustom(m))
                .environment(\.cometChatLoggedInUserID, currentUserID))
    }
}

/// Presents the menu, and closes it at once when its message goes (no exit animation — the
/// message it points at is gone).
private struct MenuPresentation: ViewModifier {
    @Binding var isPresented: Bool
    let closeNow: Bool
    let onCloseNow: () -> Void
    let onDismissed: () -> Void
    let onPresented: () -> Void
    let itemCount: Int
    let keyboard: MessageMenuKeyboard
    let menu: (_ presented: Bool, _ dismiss: @escaping () -> Void) -> AnyView

    func body(content: Content) -> some View {
        content
            .background { MessageMenuKeyboard.Anchor(keyboard: keyboard) }
            .modifier(MessagePopupPresenter(isPresented: $isPresented, itemCount: itemCount, menu: menu,
                                            onDismiss: onDismissed, onPresented: onPresented))
            .onChange(of: closeNow) { _, now in if now { onCloseNow() } }
    }
}

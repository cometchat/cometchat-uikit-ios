import UIKit
import CometChatSDK
import CometChatCore

// The one presentation seam for the components the list routes to but does not own (batch plan
// §2.2): the reaction list, message information and the emoji keyboard as system sheets, the flag
// message as v5's full-screen card (`.overFullScreen`, unanimated — v5 `CometChatMessageList.swift:2470-2474`).
// Every case is real; the placeholder remains for a case with nothing to show.

/// What the list presents over its host.
@MainActor
enum MessageListSatellite {
    /// The reaction list for `message`, opened on `emoji` — a `.medium` sheet with a grabber.
    case reactionList(BaseMessage, String)
    /// Message information for `message` — a `.medium` + `.large` sheet.
    case messageInformation(BaseMessage)
    /// The emoji keyboard, adding to `message` — a 400 pt sheet with a grabber.
    case emojiKeyboard(ChatMessage)
    /// The flag-message card for `message` — `.overFullScreen`, over the chat, unanimated.
    case flagMessage(BaseMessage)

    /// The case's name — the placeholder's accessibility identifier suffix.
    var name: String {
        switch self {
        case .reactionList: "reactionList"
        case .messageInformation: "messageInformation"
        case .emojiKeyboard: "emojiKeyboard"
        case .flagMessage: "flagMessage"
        }
    }

    /// The flag message is v5's full-screen card; the other three are sheets.
    var isFullScreen: Bool {
        if case .flagMessage = self { return true }
        return false
    }
}

/// What a case shows until its component lands.
@MainActor
final class MessageListSatellitePlaceholder: UIViewController {
    let satellite: MessageListSatellite

    init(_ satellite: MessageListSatellite) {
        self.satellite = satellite
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .clear
        view.accessibilityIdentifier = "cometchat.messageList.satellite.\(satellite.name)"
    }
}

extension CometChatMessageList {

    /// The detent of the emoji keyboard's sheet — Kotlin's 400 dp, v5's declared `shortFormHeight`.
    static let emojiKeyboardSheetHeight: CGFloat = 400

    /// Presents `satellite` over ``presentingController`` and returns what it presented; `nil` when
    /// the list has no controller to present from.
    @discardableResult
    func presentSatellite(_ satellite: MessageListSatellite) -> UIViewController? {
        guard let presenter = presentingController else { return nil }
        let controller = satelliteController(for: satellite)
        presenter.present(controller, animated: !satellite.isFullScreen)
        return controller
    }

    /// The controller a case presents, its presentation configured: a placeholder until each
    /// component's branch lands; the emoji keyboard, the reaction list and message information are real.
    func satelliteController(for satellite: MessageListSatellite) -> UIViewController {
        switch satellite {
        case .reactionList(let message, _):
            let controller = reactionList(for: message)
            configureSheet(controller, detents: [.medium()], grabber: true)
            return controller
        case .messageInformation(let message):
            let controller = messageInformation(for: message)
            configureSheet(controller, detents: [.medium(), .large()], grabber: true)
            // The system's radius unless the screen's style sets one (v5 `MessageInformationStyle.cornerRadius`).
            if let screen = controller.viewControllers.first as? CometChatMessageInformation, screen.style.cornerRadius > 0 {
                controller.sheetPresentationController?.preferredCornerRadius = screen.style.cornerRadius
            }
            return controller
        case .emojiKeyboard(let message):
            let controller = emojiKeyboard(for: message)
            let height = Self.emojiKeyboardSheetHeight
            configureSheet(controller, detents: [.custom(identifier: .init("cometchat.emojiKeyboard")) { _ in height }],
                           grabber: true)
            return controller
        case .flagMessage(let message):
            return flagMessage(for: message)
        }
    }

    /// The report dialog for `message` (report/CometChatUIKit.md §8) — Kotlin's
    /// `showFlagMessageDialog` (KML `:4168-4201`) with v5's presentation (V5L `:2468-2474`): the
    /// message id, ``hideFlagRemarkFeild`` and ``flagReasonLocalizer`` — v5's, both live (RP B-7,
    /// B-9) — and Kotlin's dismiss-on-scrim; no style and no texts (B-9: integrators style it through
    /// `CometChatFlagMessage.style`). Report starts the spinner and flags through the list's store
    /// (KML `:4187`); Cancel and the X dismiss (`:4190-4193`). The dialog fetches its own reasons, so
    /// it is up before the SDK answers. ``handleFlagState(_:)`` takes it from there.
    func flagMessage(for message: BaseMessage) -> CometChatFlagMessage {
        let dialog = CometChatFlagMessage()
        dialog.modalPresentationStyle = .overFullScreen
        dialog.set(messageId: message.id)
        if let store = makeFlagMessageStore(message.id) { dialog.set(store: store) }
        dialog.hideFlagRemarkFeild = hideFlagRemarkFeild
        dialog.flagReasonLocalizer = flagReasonLocalizer
        dialog.dismissOnTapOutside = true
        let id = message.id
        dialog.set(onReport: { [weak self, weak dialog] detail in
            dialog?.startReporting()
            self?.store.flagMessage(messageID: id, reason: detail.reasonId, remark: detail.remark ?? "")
        })
        let close: () -> Void = { [weak self, weak dialog] in
            guard let self, let dialog else { return }
            self.dismissFlagMessage(dialog)
            if self.currentFlagMessage === dialog { self.currentFlagMessage = nil }
        }
        dialog.set(onCancel: close)
        dialog.set(onClose: close)
        currentFlagMessage = dialog
        return dialog
    }

    /// Kotlin's `handleFlagState` (KML `:1066-1087`): success dismisses the dialog — silently (B-5);
    /// an error stops its spinner and shows its line, which then stays through a retry (K-10). Both
    /// reset. The list's own `onError` is not called, as on neither Android list.
    func handleFlagState(_ state: MessageFlagState) {
        switch state {
        case .success:
            if let dialog = currentFlagMessage { dismissFlagMessage(dialog) }
            currentFlagMessage = nil
            store.resetFlagState()
        case .error:
            currentFlagMessage?.stopReporting()
            currentFlagMessage?.showError(true)
            store.resetFlagState()
        case .idle, .inProgress:
            break
        }
    }

    /// The emoji keyboard for `message` (emojikeyboard/CometChatUIKit.md §7.2): styled from
    /// ``emojiKeyboardStyle``; on the glass path its background is cleared so the system sheet's
    /// material shows (`GlassRendering.isMaterial`, the popup's own gate), otherwise v5's
    /// `background1`. A pick is v5's medium haptic, then `addReaction` — add only, never a toggle
    /// (Kotlin `:4370`, `:4432`; android-bugs.md EK22) — then the sheet closes. No long-press handler
    /// is set (EK12).
    func emojiKeyboard(for message: ChatMessage) -> CometChatEmojiKeyboard {
        let keyboard = CometChatEmojiKeyboard()
        let style = emojiKeyboardStyle.copyStyle()
        if GlassRendering.isMaterial(renderPath: theme.renderPath,
                                     reduceTransparency: UIAccessibility.isReduceTransparencyEnabled) {
            style.background = .clear
        }
        keyboard.style = style
        keyboard.setOnClick { [weak self, weak keyboard] emoji in
            guard let self else { return }
            self.emojiPickHaptic()
            self.store.addReaction(message, emoji: emoji.emoji)
            if let keyboard { self.dismissPresented(keyboard, {}) }
        }
        return keyboard
    }

    /// The reaction list for `message` (reactionlist/CometChatUIKit.md §9): a fresh controller —
    /// one store per open (RL-Q01) — with the list's ``reactionListConfiguration`` and its
    /// ``set(reactionsRequestBuilder:)`` builder (RL13, RL14 — live); **no** default reaction (the
    /// Kotlin host's order opens on All, RL2). A row tap fires the configuration's
    /// `onTappedToRemoveClicked`, the list's `onReactionListItemClick` **and** the delegate's. The
    /// sheet's `onEmpty` dismisses it, and runs twice as Kotlin's does — when the tabs run out and
    /// again on the empty state (`KRL:309-316`, `:393-402`; RL10); the second dismissal is a no-op.
    /// `preferredCornerRadius` is not set: the radius is the system's (RL-V1).
    func reactionList(for message: BaseMessage) -> CometChatReactionList {
        let list = CometChatReactionList().set(store: makeReactionListStore())
        list.set(message: message)
        list.set(configuration: reactionListConfiguration)
        if let reactionsRequestBuilder { list.set(reactionRequestBuilder: reactionsRequestBuilder) }
        let configured = reactionListConfiguration?.onTappedToRemoveClicked
        list.set(onClick: { [weak self] reaction, message in
            configured?(reaction, message)
            guard let self else { return }
            self.onReactionListItemClick?(reaction, message)
            self.delegate?.onReactionListItemClick?(reaction: reaction, message: message)
        })
        let dismiss: () -> Void = { [weak self, weak list] in
            guard let self, let list else { return }
            self.dismissPresented(list, {})
        }
        list.onTabsEmptied = dismiss
        list.set(onEmpty: dismiss)
        return list
    }

    /// Message information for `message` (messageinformation/CometChatUIKit.md §10) — v5's
    /// `didMessageInformationClicked` (VLP `:309-331`), minus the snapshot: the screen in a navigation
    /// controller, with the list's ``dateTimeFormatter``, its templates and — §6.1 A10 — its text
    /// formatters (the Kotlin list hands none, MI12; v5's snapshot was formatted); an error reaches the
    /// list's `onError` and its delegate; then ``messageInformationConfiguration`` is applied — live,
    /// v5's `//TODO` made good (§6.1 A2; MI13, MI-V5); the message is set last, so the bubble renders
    /// from all of it (MI14).
    func messageInformation(for message: BaseMessage) -> UINavigationController {
        let screen = CometChatMessageInformation()
        if let store = makeMessageInformationStore() { screen.set(store: store) }
        screen.dateTimeFormatter = dateTimeFormatter
        screen.set(templates: Array(templates.values))
        screen.set(textFormatters: store.textFormatters)
        screen.setOnError { [weak self] error in
            self?.report(CometChatError(code: error.errorCode, message: error.errorDescription))
        }
        messageInformationConfiguration?.apply(to: screen)
        screen.set(message: message)
        return UINavigationController(rootViewController: screen)
    }

    private func configureSheet(_ controller: UIViewController, detents: [UISheetPresentationController.Detent],
                                grabber: Bool) {
        controller.modalPresentationStyle = .pageSheet
        guard let sheet = controller.sheetPresentationController else { return }
        sheet.detents = detents
        sheet.prefersGrabberVisible = grabber
    }
}

import SwiftUI
import CometChatSDK
#if canImport(CometChatUI)
import CometChatUI
#endif
import CometChatCore

// The one presentation seam for the components the list routes to but does not own (batch plan
// §2.2): the reaction list, message information and the emoji keyboard as system sheets beside the
// Share sheet, and the flag message as v5's full-screen card over the chat (`fullScreenCover` with
// a clear background — v5 `.overFullScreen`, `CometChatMessageList.swift:2470-2474`). One enum and
// one stored value, two projections: `presentedSheet` for the `.sheet(item:)`, `flagMessage` for
// the cover. Every case is real; the placeholder is what a case shows when the row has gone.

/// What the connected list presents over itself.
enum MessageListSheet: Identifiable {
    /// The reaction list for the message, opened on the emoji — `.medium`, with a grabber.
    case reactionList(ChatMessage, String)
    /// Message information for the message — `.medium` and `.large`.
    case messageInformation(ChatMessage)
    /// The emoji keyboard, adding to the message — 400 pt, with a grabber.
    case emojiKeyboard(ChatMessage)
    /// The flag-message card for the message — full screen, over a clear background.
    case flagMessage(ChatMessage)

    /// The message id and the case, so a second open for the same message is a no-op.
    var id: String { "\(name).\(message.id)" }

    var message: ChatMessage {
        switch self {
        case .reactionList(let m, _), .messageInformation(let m), .emojiKeyboard(let m), .flagMessage(let m): m
        }
    }

    /// The case's name — the placeholder's accessibility identifier suffix.
    var name: String {
        switch self {
        case .reactionList: "reactionList"
        case .messageInformation: "messageInformation"
        case .emojiKeyboard: "emojiKeyboard"
        case .flagMessage: "flagMessage"
        }
    }

    /// The flag message is a full-screen cover; the other three are sheets.
    var isFullScreen: Bool {
        if case .flagMessage = self { return true }
        return false
    }
}

extension MessageListConnectedState {
    /// The `.sheet(item:)`'s projection of ``sheet``: every case but the flag message. Writing `nil`
    /// (the sheet was dismissed) clears only a sheet case.
    var presentedSheet: MessageListSheet? {
        get { sheet.flatMap { $0.isFullScreen ? nil : $0 } }
        set {
            if let newValue { sheet = newValue } else if sheet?.isFullScreen == false { sheet = nil }
        }
    }

    /// The flag-message cover's projection of ``sheet``. Writing `nil` (the cover was dismissed)
    /// clears only the flag message.
    var flagMessage: ChatMessage? {
        get {
            if case .flagMessage(let message)? = sheet { return message }
            return nil
        }
        set {
            if let newValue { sheet = .flagMessage(newValue) } else if sheet?.isFullScreen == true { sheet = nil }
        }
    }
}

/// Presents the list's satellites: one `.sheet(item:)` for the three sheets and a clear-background
/// `fullScreenCover` for the flag message.
struct MessageListSatellitePresenter: ViewModifier {
    @Binding var sheet: MessageListSheet?
    @Binding var flagMessage: ChatMessage?
    /// A pick in the emoji keyboard's sheet, with the message the sheet was opened for.
    var onEmojiPicked: (ChatMessage, String) -> Void = { _, _ in }
    /// The reaction list sheet's content for a message; `nil` shows the placeholder.
    var reactionList: ((ChatMessage) -> AnyView)? = nil
    /// The message-information sheet's content for a message; `nil` shows the placeholder.
    var messageInformation: ((ChatMessage) -> AnyView)? = nil
    /// The report dialog for a message; `nil` shows the placeholder.
    var flagMessageDialog: ((ChatMessage) -> AnyView)? = nil

    func body(content: Content) -> some View {
        content
            .sheet(item: $sheet) { sheet in
                MessageListSatelliteSheet(sheet: sheet, onEmojiPicked: onEmojiPicked, reactionList: reactionList,
                                          messageInformation: messageInformation)
            }
            .fullScreenCover(item: $flagMessage) { message in
                Group {
                    if let flagMessageDialog { flagMessageDialog(message) }
                    else { MessageListSatellitePlaceholder(sheet: .flagMessage(message)) }
                }
                .presentationBackground(.clear)
            }
    }
}

/// A sheet case: its content and its detents.
struct MessageListSatelliteSheet: View {
    let sheet: MessageListSheet
    var onEmojiPicked: (ChatMessage, String) -> Void = { _, _ in }
    var reactionList: ((ChatMessage) -> AnyView)? = nil
    var messageInformation: ((ChatMessage) -> AnyView)? = nil

    var body: some View {
        content
            .presentationDetents(Self.detents(for: sheet))
            .presentationDragIndicator(.visible)
    }

    @ViewBuilder private var content: some View {
        switch sheet {
        case .emojiKeyboard(let message):
            MessageListEmojiKeyboardSheet(message: message, onPick: onEmojiPicked)
        case .reactionList(let message, _):
            if let reactionList { reactionList(message) } else { MessageListSatellitePlaceholder(sheet: sheet) }
        case .messageInformation(let message):
            if let messageInformation { messageInformation(message) } else { MessageListSatellitePlaceholder(sheet: sheet) }
        default:
            MessageListSatellitePlaceholder(sheet: sheet)
        }
    }

    /// The reaction list `.medium`, message information `.medium` + `.large`, the emoji keyboard
    /// 400 pt — Kotlin's 400 dp, v5's declared `shortFormHeight`.
    static func detents(for sheet: MessageListSheet) -> Set<PresentationDetent> {
        switch sheet {
        case .reactionList: [.medium]
        case .messageInformation: [.medium, .large]
        case .emojiKeyboard: [.height(EmojiKeyboardMetrics.sheetHeight)]
        case .flagMessage: [.large]
        }
    }

    /// 400 — ``EmojiKeyboardMetrics/sheetHeight``.
    static let emojiKeyboardHeight: CGFloat = EmojiKeyboardMetrics.sheetHeight
}

/// What a case shows until its component lands: nothing, findable by its identifier.
struct MessageListSatellitePlaceholder: View {
    let sheet: MessageListSheet

    var body: some View {
        // An element of its own, so a UI test finds it: a bare clear colour is not one.
        Color.clear
            .accessibilityElement()
            .accessibilityLabel(sheet.name)
            .accessibilityIdentifier("cometchat.messageList.satellite.\(sheet.name)")
    }
}

/// The emoji keyboard's sheet content (emojikeyboard/CometChatSwiftUI.md §4.2): the connected
/// keyboard filling the 400 pt detent — the strip at the top, the grid down to the bottom safe area.
/// On the glass path the system sheet's own material shows through a clear keyboard; otherwise the
/// sheet is v5's opaque `background1` (`GlassRendering.isMaterial`, the one rule). No style comes
/// from the list, as Compose passes none (CML:2490).
struct MessageListEmojiKeyboardSheet: View {
    let message: ChatMessage
    let onPick: (ChatMessage, String) -> Void

    @Environment(\.cometChatRenderPath) private var renderPath
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.cometChatTheme) private var theme
    @Environment(\.colorScheme) private var colorScheme

    var isMaterial: Bool { GlassRendering.isMaterial(renderPath: renderPath, reduceTransparency: reduceTransparency) }

    /// The keyboard's style: clear on the material path, the Kit default otherwise.
    static func keyboardStyle(material: Bool) -> CometChatEmojiKeyboardStyle {
        material ? CometChatEmojiKeyboardStyle(backgroundColor: .clear) : CometChatEmojiKeyboardStyle()
    }

    var body: some View {
        // The long press is not passed: every Kit host leaves it unset (android-bugs.md EK12).
        let keyboard = CometChatSwiftUI.CometChatEmojiKeyboard(
            style: Self.keyboardStyle(material: isMaterial),
            onClick: { emoji in onPick(message, emoji) })
        if isMaterial {
            keyboard
        } else {
            keyboard.presentationBackground(theme.colors(for: colorScheme).background1)
        }
    }
}

/// The reaction list's sheet content (reactionlist/CometChatSwiftUI.md §4): the connected list over
/// the message, in the `.medium` detent. On the glass path the system sheet's material shows
/// through — the list's background is cleared unless the host styled it, as the emoji keyboard's
/// sheet does; otherwise the sheet is v5's opaque `background1` (`GlassRendering.isMaterial`, the
/// one rule; batch X2). The radius is the system's (RL-Q11).
struct MessageListReactionListSheet: View {
    let message: BaseMessage
    let reactionsRequestBuilder: ReactionsRequestBuilder?
    let style: CometChatReactionListStyle
    let onEmpty: () -> Void
    /// The sheet's store; `nil` — always, from the list — makes a fresh one per open (RL-Q01).
    var store: CometChatReactionListStore? = nil

    @Environment(\.cometChatRenderPath) private var renderPath
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.cometChatTheme) private var theme
    @Environment(\.colorScheme) private var colorScheme

    var isMaterial: Bool { GlassRendering.isMaterial(renderPath: renderPath, reduceTransparency: reduceTransparency) }

    /// The list's style in the sheet: on the material path, a clear background unless one was set.
    static func sheetStyle(_ style: CometChatReactionListStyle, material: Bool) -> CometChatReactionListStyle {
        guard material, style.backgroundColor == nil else { return style }
        var clear = style
        clear.backgroundColor = .clear
        return clear
    }

    var body: some View {
        let list = CometChatReactionList(baseMessage: message, store: store, reactionsRequestBuilder: reactionsRequestBuilder,
                                         style: Self.sheetStyle(style, material: isMaterial), onEmpty: onEmpty)
        if isMaterial {
            list
        } else {
            list.presentationBackground(style.backgroundColor ?? theme.colors(for: colorScheme).background1)
        }
    }
}

/// The report dialog in the list's cover (report/CometChatSwiftUI.md §4): its own view, so the
/// dialog's spinner and error line follow the list's store and state — read in this body, they are
/// observed here rather than by whoever built the cover.
struct MessageListFlagMessageCover: View {
    let message: ChatMessage
    let raw: BaseMessage
    let store: MessageListStore
    let ui: MessageListConnectedState
    let hideFlagRemarkInputField: Bool
    let renderPath: RenderPath
    let close: () -> Void

    var body: some View {
        CometChatFlagMessage(
            message: raw,
            store: ui.makeFlagMessageStore?(raw.id),
            showRemarkField: !hideFlagRemarkInputField,                // §6.1 A2 — live (RP B-7)
            showError: ui.flagMessageShowError,
            showProgress: store.flagState == .inProgress,
            dismissOnClickOutside: true,                               // Kotlin's Dialog (analysis §2.5)
            onReportClick: { [store, message] detail in
                store.flagMessage(message, reason: detail.reasonId, remark: detail.remark ?? "")
            },
            onCancelClick: close,
            onCloseClick: close,
            onDismiss: close)
            .cometChatRenderPath(renderPath)                           // §6.1 C1 — the list's own path
    }
}

extension EnvironmentValues {
    /// The reaction list sheet's style, set by `.cometChatMessageListReactionListStyle(_:)`.
    @Entry public var cometChatMessageListReactionListStyle: CometChatReactionListStyle? = nil
}

extension View {
    /// Styles the reaction list sheet of every message list in this subtree — the cascading form of
    /// the list's `reactionListStyle:` parameter, which wins when it is set.
    public func cometChatMessageListReactionListStyle(_ style: CometChatReactionListStyle) -> some View {
        environment(\.cometChatMessageListReactionListStyle, style)
    }
}

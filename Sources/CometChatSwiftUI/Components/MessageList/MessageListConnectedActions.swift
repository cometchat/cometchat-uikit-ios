import SwiftUI
import CometChatSDK
#if canImport(CometChatUI)
import CometChatUI
#endif
import CometChatCore

// What the connected list does when a row, a menu option or a bubble is tapped — Compose's
// `CometChatMessageList` (ML, `messagelist/ui/CometChatMessageList.kt` at ff3d94b42) and the
// defaults its renderer keeps (ICR, `shared/messagebubble/InternalContentRenderer.kt`). The pure
// list raises; this decides; the store acts (plan §7 `message-list/connected`).

extension CometChatMessageList {

    // MARK: - Menu options (ML `:941-1051`)

    /// `handleMessageOptionSelected`: Delete asks first; Pin and Save call at once, Unpin and Unsave
    /// ask; Copy, Edit, Reply, Mark unread and Translate are the store's; then Reply in thread, Thread
    /// subscription, Share and Message privately here. Message information opens its sheet
    /// (`MessageListSheet.messageInformation`, Compose `showMessageInformation`, CML `:1017-1020`);
    /// Report opens `CometChatFlagMessage` full screen (`MessageListSheet.flagMessage`; Kotlin
    /// `showFlagMessageDialog`, KML `:4168-4201`). Every option ends at `onMessageOptionClick`
    /// (ML `:1043-1045`).
    func optionSelected(_ option: MessageOption, of message: ChatMessage) {
        let id = option.id
        let handled: Bool
        switch id {
        case .delete:
            // Compose sets the dialog from here, bypassing the view model's flow (ML `:954-960`).
            ui.deleteConfirmation = message
            handled = true
        case .pin, .save, .unpin, .unsave:
            handled = store.handlePinSaveOption(id, message: message)
        default:
            handled = store.handleMessageOptionClick(id, message: message)
        }
        if !handled {
            switch id {
            case .replyInThread: forward(message, to: onThreadRepliesClick)
            case .threadSubscription: store.toggleThreadSubscription(message)
            case .share: share(message)
            // The sender goes to `onMessagePrivately` when fetched; without it, nothing (L197).
            case .messagePrivately: store.fetchMessageSender(message)
            case .messageInformation: ui.sheet = .messageInformation(message)
            case .report: openFlagMessage(message)
            default: break
            }
        }
        guard let onMessageOptionClick, let raw = store.sdkMessage(for: message) else { return }
        onMessageOptionClick(raw, id.rawValue, option.title)
    }

    // MARK: - Reactions (ML `:1970-1989`, `:2330-2335`)

    /// A chip: `onReactionClick`, else toggle — remove the reaction when it is mine, add it otherwise.
    func reactionClicked(_ message: ChatMessage, _ emoji: String) {
        if let onReactionClick {
            guard let raw = store.sdkMessage(for: message) else { return }
            onReactionClick(raw, emoji)
            return
        }
        if message.reactions.contains(where: { $0.emoji == emoji && $0.reactedByMe }) {
            store.removeReaction(message, emoji: emoji)
        } else {
            store.addReaction(message, emoji: emoji)
        }
    }

    /// The menu's bar: `onQuickReactionClick`, else **add** — never a toggle, so one already mine is
    /// sent again (ML `:2330-2335`; android-bugs.md L199).
    func quickReactionClicked(_ message: ChatMessage, _ emoji: String) {
        if let onQuickReactionClick {
            guard let raw = store.sdkMessage(for: message) else { return }
            onQuickReactionClick(raw, emoji)
            return
        }
        store.addReaction(message, emoji: emoji)
    }

    // MARK: - The jump (ML `:1199-1220`, `:1312-1334`)

    /// A quote was tapped: a held message is scrolled to and highlighted here; any other is the
    /// store's jump (`goToMessage(id, highlight = true)`).
    func messagePreviewClicked(_ quoted: QuotedMessage) {
        let id = quoted.messageID
        if store.messages.contains(where: { $0.id == id }) {
            ui.quoteTarget = id
        } else {
            store.goToMessage(id, highlight: true)
        }
    }

    /// The pure list scrolled to its target: the store's is cleared — and highlighted when asked,
    /// and the `goToMessageId` binding reset — or the quote's highlighted (ML `:1315-1331`, `:1207-1213`).
    func scrollLanded(_ id: MessageID) {
        if id == store.scrollToMessageID {
            store.clearScrollToMessage()
            if store.highlightScroll {
                ui.highlightedMessageId = id
                store.clearHighlightScroll()
            }
            if goToMessageId.wrappedValue != nil {
                store.clearGoToMessageID()
                goToMessageId.wrappedValue = nil
            }
        }
        if id == ui.quoteTarget {
            ui.quoteTarget = nil
            ui.highlightedMessageId = id
        }
    }

    // MARK: - Share (ML `shareMessage`, `:2563-2697`)

    /// Share: a text message's text (L195); an image's file; any other media's file, saved under the
    /// message id glued to its name — `"${message.id}${fileName}"` (`:2642`). Nothing for a message
    /// with neither, and nothing when the file cannot be fetched (only logged, as Compose).
    func share(_ message: ChatMessage) {
        // The bubble the menu was opened on — the share sheet's popover hangs on it (`cometChatShare`).
        let source = CometChatShareSource.message(message.id)
        if message.kind == .text {
            guard let text = store.shareText(for: message), !text.isEmpty else { return }
            ui.shareItem = MessageListShareItem(items: [text], source: source)
            return
        }
        guard let attachment = message.media?.attachment, let url = attachment.url?.absoluteString else { return }
        let isImage = message.kind == .image
        let name = isImage ? attachment.fileName : "\(message.id)\(attachment.fileName)"
        let mime = attachment.mimeType.isEmpty ? (isImage ? "image/*" : "*/*") : attachment.mimeType
        let downloader = MediaDownloader(behavior: .swiftUI)
        let ui = ui
        ui.shareTask = Task { @MainActor in
            guard let file = await downloader.fileToShare(url: url, fileName: name, mimeType: mime) else { return }
            ui.shareItem = MessageListShareItem(items: [file], source: source)
        }
    }

    // MARK: - Bubbles

    /// The bubbles' taps the pure list raises to the environment, answered as Compose's renderer
    /// answers them.
    var bubbleActions: MessageListBubbleActions {
        MessageListBubbleActions(store: store, enableMultipleAttachments: enableMultipleAttachments,
                                 imageViewer: binding(\.imageViewerRequest), videoViewer: binding(\.videoViewerRequest),
                                 systemVideo: binding(\.systemVideoURL), quickLook: binding(\.quickLookURL),
                                 callCover: ui.callCover, meetingTitle: group?.name ?? user?.name ?? "",
                                 meetingAvatarURL: group?.icon.flatMap(URL.init(string:)))
    }
}

/// What the share sheet is handed.
struct MessageListShareItem: Identifiable {
    let id = UUID()
    let items: [Any]
    /// The source view the popover hangs on, on a regular width: the shared message's bubble.
    var source: String?
}

/// The bubbles' environment actions (bubbles.md B6; imageviewer.md §8). Only `Sendable` pieces are
/// captured — the store and the presentation bindings.
struct MessageListBubbleActions: ViewModifier {
    let store: MessageListStore
    let enableMultipleAttachments: Bool
    @Binding var imageViewer: MediaViewerRequest?
    @Binding var videoViewer: MediaViewerRequest?
    @Binding var systemVideo: URL?
    @Binding var quickLook: URL?
    /// The list's cover for a meeting Join opens, when no root presenter is installed.
    let callCover: CallCoverState
    /// The meeting's name and picture for its call screen — the group's.
    let meetingTitle: String
    let meetingAvatarURL: URL?
    @Environment(\.openURL) private var openURL
    /// A Join handler the host set above the list. It wins over the list's default.
    @Environment(\.cometChatMeetingJoinClick) private var hostMeetingJoin
    @Environment(\.cometChatCallCoordinator) private var injectedCoordinator

    func body(content: Content) -> some View {
        let store = store, multiple = enableMultipleAttachments, openURL = openURL
        let present = MediaPresentation(imageViewer: $imageViewer, videoViewer: $videoViewer, systemVideo: $systemVideo)
        let quickLook = $quickLook
        let meetingJoin = hostMeetingJoin
            ?? Self.meetingJoin(coordinator: CallCoordinator.resolved(injectedCoordinator), cover: callCover,
                                title: meetingTitle, avatarURL: meetingAvatarURL)
        return content
            // The media tiles and the audio stack's broken cards (ICR `:716-770`, `:827-899`;
            // `CometChatAudiosBubble.kt:406-414`).
            .cometChatMessageMediaClick(MessageMediaClickAction { message, index, _ in
                present(Self.route(message, index: index, enableMultipleAttachments: multiple))
            })
            // ICR `openFileAttachment` (`:519-568`): the message's local copy first, else its remote
            // file — the single attachment, whatever card was tapped (L10).
            .cometChatMessageFileClick(MessageFileClickAction { message, index in
                if let path = message.media?.localPath, FileManager.default.fileExists(atPath: path) {
                    quickLook.wrappedValue = URL(fileURLWithPath: path)
                    return
                }
                let content = FileBubbleContent(message, enableMultipleAttachments: multiple)
                if let url = content.fileToOpen(tapped: index, behavior: .swiftUI)?.url { openURL(url) }
            })
            // ICR `downloadFileAttachment` / `downloadAllFileAttachments` (`:583-616`): saved, no toast.
            .cometChatMessageDownload(MessageDownloadAction { message, target in
                Self.downloads(message, target, enableMultipleAttachments: multiple).forEach {
                    MediaDownloader(behavior: .swiftUI).download(url: $0.url, fileName: $0.fileName)
                }
            })
            // The poll bubble's default vote (`CometChatPollBubble.kt:115-152`).
            .cometChatPollVote(PollVoteAction { _, vote in store.vote(vote) })
            // The collaborative bubble's default: a non-empty link, opened (`CometChatCollaborativeBubble.kt:157-166`).
            .cometChatCollaborativeJoinClick(MessageCollaborativeJoinAction { _, link in
                guard !link.isEmpty, let url = URL(string: link) else { return }
                openURL(url)
            })
            // Every card action also goes out as `CardActionClicked` (L9).
            .cometChatCardActionClicked { message, event in store.cardActionClicked(message, actionEvent: event) }
            // The meeting bubble's Join: the conference (ICR `:1452-1457`), joined through the
            // coordinator — unless the host handles Join itself.
            .cometChatMeetingJoinClick(meetingJoin)
    }

    /// Join opens the meeting with the session id the Kit wrote, read here rather than from the
    /// bubble's argument — Compose's own handler ignores that argument too, since the bubble
    /// reads a key the Kit does not write (android-bugs.md L155, ruled "Leave").
    static func meetingJoin(coordinator: CallCoordinator, cover: CallCoverState, title: String,
                            avatarURL: URL?) -> MessageMeetingJoinAction {
        MessageMeetingJoinAction { message, _ in
            guard let meeting = MeetingSession(message.custom) else { return }
            let joined = coordinator.joinMeeting(sessionID: meeting.sessionID, kind: meeting.kind,
                                                 title: title, avatarURL: avatarURL)
            cover.present(.ongoing(joined), on: coordinator)
        }
    }

    /// What a media tap opens (Core's `MessageMediaRoute`, `.swiftUI`). An audio message's taps
    /// come from its broken cards. "+N" arrives as the first tile, which opens the grid from page 0,
    /// as Compose's `onMoreClick` does.
    static func route(_ message: ChatMessage, index: Int, enableMultipleAttachments: Bool) -> MessageMediaRoute {
        if message.kind == .audio || message.kind == .voiceNote {
            return AudioBubbleContent(message, enableMultipleAttachments: enableMultipleAttachments)
                .brokenCardRoute(at: index)
        }
        guard let kind = MediaBubbleKind(message.kind) else { return .none }
        let attachments = enableMultipleAttachments
            ? message.attachments
            : (message.media?.legacyAttachments(.swiftUI) ?? message.attachments)
        return MessageMediaRoute.forTap(kind: kind, attachments: attachments, index: index,
                                        legacy: !enableMultipleAttachments, behavior: .swiftUI)
    }

    /// What a download control saves — the file bubble's rules, the audio cards' for an audio message.
    static func downloads(_ message: ChatMessage, _ target: MessageDownloadTarget,
                          enableMultipleAttachments: Bool) -> [FileDownload] {
        switch (target, message.kind) {
        case (.attachment(let index), .audio), (.attachment(let index), .voiceNote):
            return AudioBubbleContent(message).download(at: index).map { [$0] } ?? []
        case (.attachment(let index), _):
            return FileBubbleContent(message, enableMultipleAttachments: enableMultipleAttachments)
                .download(at: index).map { [$0] } ?? []
        case (.all, _):
            return FileBubbleContent(message, enableMultipleAttachments: enableMultipleAttachments).downloadAll()
        }
    }
}

/// Opens a route's presentation.
struct MediaPresentation: Sendable {
    let imageViewer: Binding<MediaViewerRequest?>
    let videoViewer: Binding<MediaViewerRequest?>
    let systemVideo: Binding<URL?>

    @MainActor func callAsFunction(_ route: MessageMediaRoute) {
        switch route {
        case .imageViewer(let request): imageViewer.wrappedValue = request
        case .videoViewer(let request): videoViewer.wrappedValue = request
        case .systemPlayer(let url, _): systemVideo.wrappedValue = URL(string: url)
        case .none: break
        }
    }
}

/// The delete confirmation (ML `:2180-2204`). Behaviour is Compose's: title, body, Delete and
/// Cancel; not dismissed by a tap outside; Delete deletes. The look is v5's system alert, Delete
/// destructive (v5 `CometChatMessageList.swift:2438-2455`) — the pin / save confirmation's pattern.
struct DeleteConfirmationAlert: ViewModifier {
    @Binding var message: ChatMessage?
    let onDelete: (ChatMessage) -> Void
    /// The message on screen, kept while the alert animates away.
    @State private var shown: ChatMessage?

    func body(content: Content) -> some View {
        content
            // On its own presenter, so Cancel is drawn in `textPrimary` and the list keeps the
            // host's tint (`cometChatAlertTint`, ENG-57722).
            .background {
                Color.clear
                    .alert(CometChatStrings.deleteMessageConfirmTitle,
                           isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) {
                        Button(CometChatStrings.cancel, role: .cancel) {}
                            .accessibilityIdentifier("cometchat.deleteConfirmation.cancel")
                        Button(CometChatStrings.optionDelete, role: .destructive) { if let shown { onDelete(shown) } }
                            .accessibilityIdentifier("cometchat.deleteConfirmation.confirm")
                    } message: {
                        Text(CometChatStrings.deleteMessageConfirmBody)
                    }
                    .cometChatAlertTint()
            }
            .onChange(of: message, initial: true) { _, new in if let new { shown = new } }
    }
}

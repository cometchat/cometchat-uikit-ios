import Foundation
import CometChatSDK
#if canImport(CometChatUI)
import CometChatUI
#endif
import CometChatCore

// What Compose's composer does on top of its view model, apart from the view so each
// step is testable: the send (MC:2083-2148), the attachment menu's remembered list
// (MC:1365-1392) and the latest callbacks for the long-lived error collector.

// MARK: - Send

@MainActor
enum ComposerSend {

    /// Compose's `handleSend` (MC:2083-2148):
    ///
    /// 1. The segments' markdown, mentions replaced (`MessageComposerInputState.textToSend`).
    /// 2. With every staged attachment uploaded: send the batch with the text as caption
    ///    (none when blank), end typing, clear — **no `onSendButtonClick`**.
    /// 3. Blank text sends nothing.
    /// 4. With `onSendButtonClick`: build the message, run the formatters'
    ///    `handlePreMessageSend`, hand it over and send nothing — in edit mode too, where no
    ///    edit is made and edit mode stays on (android-bugs #1).
    /// 5. Otherwise edit (and leave edit mode on the tap, not the result), or build, prepare
    ///    and send the message.
    /// 6. End typing and clear the input — the message is handed off (plan D10).
    static func handleSend(store: MessageComposerStore, state: MessageComposerInputState,
                           enableMultipleAttachments: Bool,
                           onSendButtonClick: ((BaseMessage) -> Void)?) {
        let textToSend = state.textToSend
        let formatters = state.effectiveTextFormatters

        let hasStagedAttachments = enableMultipleAttachments && !store.attachmentTiles.isEmpty
        if hasStagedAttachments && store.attachmentsAllUploaded {
            store.sendStagedAttachments(caption: KotlinString.isBlank(textToSend) ? nil : textToSend)
            store.endTyping()
            state.clear()
            return
        }

        if KotlinString.isBlank(textToSend) { return }

        if let onSendButtonClick {
            if let message = store.createTextMessage(textToSend) {
                for formatter in formatters { formatter.handlePreMessageSend(message) }
                onSendButtonClick(message)
            }
        } else if store.editMessage != nil {
            store.editMessage(textToSend)
            store.clearEditMessage()
        } else if let message = store.createTextMessage(textToSend) {
            for formatter in formatters { formatter.handlePreMessageSend(message) }
            store.sendTextMessageWithMentions(message)
        } else {
            store.sendTextMessage(textToSend)
        }
        store.endTyping()
        state.clear()
    }
}

// MARK: - The attachment menu's list (android-bugs #8)

/// Compose's `remember(showCameraOption, …, showCollaborativeWhiteboardOption) {
/// getDefaultAttachmentOptions(…) }` (MC:1365-1392): the menu's list is built while the
/// composer renders and rebuilt **only** when one of the store's eight visibility flags
/// changes — not when the custom options, the receiver or the thread change. So with
/// the default flags the first build (before any effect ran: no custom options, no
/// thread) is the one that stays, and custom options and the thread filter may never
/// appear (android-bugs #8).
///
/// The remembered value lives inside the input row, which Compose drops while recording
/// (MC:1314-1337), so leaving recording builds it afresh — copied.
@MainActor
final class ComposerAttachmentMenuMemo {

    struct Key: Equatable {
        let camera, image, video, audio, file, poll, document, whiteboard: Bool
    }

    private(set) var key: Key?
    private(set) var options: [ComposerAttachmentOption] = []
    /// How many times the list was built — for tests.
    private(set) var builds = 0

    /// The list for this render: the remembered one, or a fresh one when a flag changed.
    func options(for store: MessageComposerStore) -> [ComposerAttachmentOption] {
        if store.isInRecordingMode() {
            key = nil
            return options
        }
        let current = Key(camera: store.showCameraOption, image: store.showImageOption,
                          video: store.showVideoOption, audio: store.showAudioOption,
                          file: store.showFileOption, poll: store.showPollOption,
                          document: store.showCollaborativeDocumentOption,
                          whiteboard: store.showCollaborativeWhiteboardOption)
        if key != current {
            key = current
            options = Self.build(store)
            builds += 1
        }
        return options
    }

    /// `getDefaultAttachmentOptions` with the titles and icons Compose hands it (MC:1375-1392)
    /// — here the pure composer's, by id.
    static func build(_ store: MessageComposerStore) -> [ComposerAttachmentOption] {
        let builtIns = Dictionary(uniqueKeysWithValues:
            CometChatUI.CometChatMessageComposer.builtInAttachmentOptions.map { ($0.id, $0) })
        func title(_ id: String) -> String { builtIns[id]?.title ?? "" }
        func icon(_ id: String) -> String? { builtIns[id]?.icon }
        typealias O = ComposerAttachmentOption
        return store.getDefaultAttachmentOptions(
            cameraTitle: title(O.idCamera), cameraIcon: icon(O.idCamera),
            imageTitle: title(O.idImage), imageIcon: icon(O.idImage),
            videoTitle: title(O.idVideo), videoIcon: icon(O.idVideo),
            audioTitle: title(O.idAudio), audioIcon: icon(O.idAudio),
            fileTitle: title(O.idDocument), fileIcon: icon(O.idDocument),
            pollTitle: title(O.idPoll), pollIcon: icon(O.idPoll),
            collaborativeDocumentTitle: title(O.idCollaborativeDocument),
            collaborativeDocumentIcon: icon(O.idCollaborativeDocument),
            collaborativeWhiteboardTitle: title(O.idCollaborativeWhiteboard),
            collaborativeWhiteboardIcon: icon(O.idCollaborativeWhiteboard))
    }
}

// MARK: - Errors

/// The latest `onError`, for the error collector that outlives any one render — Compose's
/// `LaunchedEffect(Unit) { errorEvent.collect { … onError?.invoke(error) } }` reads the
/// parameter of the composition it runs in (MC:1038-1053).
@MainActor
final class ComposerCallbackRelay {
    var onError: ((CometChatError) -> Void)?
}

/// MC:1038-1053 — for each error the store reports: the cap's toast when picks were
/// refused (Gate B), then `onError`, once.
@MainActor
enum ComposerErrors {
    static func handle(_ error: CometChatError, maxAttachmentCount: Int,
                       toast: (CometChatToastMessage) -> Void,
                       onError: ((CometChatError) -> Void)?) {
        if error.code == MessageComposerStore.errorMaxAttachmentsExceeded {
            toast(CometChatToastMessage(CometChatStrings.attachmentCountExceeded(maxAttachmentCount)))
        }
        onError?(error)
    }
}

import UIKit

/// The Kit's images — one asset catalog (`CometChat.xcassets`) in Core's resource bundle,
/// read by both toolkits (appearance spec §3). The raw value is the catalog name.
///
/// Most come from iOS v5 (`origin/master-v5`, spec §3.1) — the first 46, then each component's own,
/// appended; three are Android v6's drawables for
/// elements v5 lacks, converted to vectors (§3.2). Each imageset's `Contents.json` carries its
/// rendering: template unless ``renderingMode`` says original. The SwiftUI toolkit draws them
/// with `Image(_ asset:)` (CometChatUI); the UIKit toolkit with ``uiImage``.
public enum CometChatAsset: String, Sendable, CaseIterable {
    // §3.1 — v5.
    /// v5 `sticker-image`: the sticker button, closed and open.
    case sticker = "cc-sticker"
    /// v5 `sticker-image-filled`: the sticker keyboard's empty state; the reply-preview sticker glyph.
    case stickerFilled = "cc-sticker-filled"
    /// v5 `custom-send`: the send button, both states; the recorder's send.
    case send = "cc-send"
    /// v5 `linkFormatter`.
    case formatLink = "cc-format-link"
    /// v5 `numberListFormatter`.
    case formatNumberedList = "cc-format-numbered-list"
    /// v5 `blockQuoteFormatter`.
    case formatBlockquote = "cc-format-blockquote"
    /// v5 `codeFormatter`.
    case formatCode = "cc-format-code"
    /// v5 `codeBlockFormatter`.
    case formatCodeBlock = "cc-format-code-block"
    /// v5 `mediaRecorderDelete`.
    case recorderDelete = "cc-recorder-delete"
    /// v5 `mediaRecorderPause`: recording and playback.
    case recorderPause = "cc-recorder-pause"
    /// v5 `mediaRecorder`: resume.
    case recorderResume = "cc-recorder-resume"
    /// v5 `polls`: the attachment menu's Poll; the reply-preview poll glyph.
    case poll = "cc-poll"
    /// v5 `collaborative-document`.
    case collaborativeDocument = "cc-collaborative-document"
    /// v5 `collaborative-whiteboard`.
    case collaborativeWhiteboard = "cc-collaborative-whiteboard"
    /// v5 `message-deleted`: the reply-preview deleted glyph.
    case messageDeleted = "cc-message-deleted"
    /// v5 `default-sticker-image`: a sticker that failed to load. Original colours.
    case stickerPlaceholder = "cc-sticker-placeholder"
    /// v5 `drag-options-icon`: the create-poll option drag handle.
    case dragHandle = "cc-drag-handle"
    /// v5 `ai-image`: the AI button.
    case ai = "cc-ai"
    /// v5 `file-type-*`: the tray's file-chip glyphs. Original colours, vector.
    case fileTypePdf = "cc-file-type-pdf"
    case fileTypeWord = "cc-file-type-word"
    case fileTypeXlsx = "cc-file-type-xlsx"
    case fileTypePpt = "cc-file-type-ppt"
    case fileTypeZip = "cc-file-type-zip"
    case fileTypeAudio = "cc-file-type-audio"
    case fileTypeVideo = "cc-file-type-video"
    case fileTypeImage = "cc-file-type-image"
    case fileTypeText = "cc-file-type-text"
    case fileTypeLink = "cc-file-type-link"
    case fileTypeGeneric = "cc-file-type-generic"
    /// v5 `messages-wait` / `-sent` / `-delivered` / `-read` / `-error` (`ReceiptStyle.swift:12-16`):
    /// the message list's receipt art, 16 × 16 (bubbles.md §3 "Receipt"). The error mark keeps
    /// its own colours, as v5 draws it `.alwaysOriginal`.
    case messagesWait = "cc-messages-wait"
    case messagesSent = "cc-messages-sent"
    case messagesDelivered = "cc-messages-delivered"
    case messagesRead = "cc-messages-read"
    case messagesError = "cc-messages-error"

    // §3.2 — Android v6, for elements v5 lacks.
    /// `cometchat_ic_stop`: the send button while the AI generates.
    case aiStop = "cc-ai-stop"
    /// `cometchat_ic_edit`: the `Aa` toggle. Mirrors right-to-left.
    case richTextToggle = "cc-rich-text-toggle"
    /// `cometchat_ic_close`: the multi-line toolbar's close.
    case close = "cc-close"

    // §3.1 — v5, added by the message list.
    /// v5 `add-reaction` (in v5's catalog, unused there): the reactions footer's add-reaction
    /// button, which Compose draws after the chips (`InternalContentRenderer.kt:2298-2316`).
    case addReaction = "cc-add-reaction"
    /// v5 `unsupported`: the image and video grids' broken tile — an attachment whose MIME is not
    /// the grid's kind — drawn 40 × 40 (`CometChatMultiAttachmentBubbles.swift:368-374`,
    /// `:425-426`; bubbles.md §4.2). Original colours, vector.
    case unsupported = "cc-unsupported"
    /// v5 `translate-icon` (`AssetConstants.translate`): the option menu's Translate row.
    case translate = "cc-translate"
    /// v5 `send-message-in-private` (`AssetConstants.privately`): the option menu's Message
    /// privately row.
    case messagePrivately = "cc-message-privately"
    /// v5 `collaborative-document-image` / `collaborative-white-board-image`: the collaborative
    /// bubble's 232 × 140 banner, per type (`CollaborativeDocumentViewModel.swift:127`,
    /// `CollaborativeWhiteboardViewModel.swift:124`; bubbles.md §4.12). Original colours.
    case collaborativeDocumentBanner = "cc-collaborative-document-banner"
    case collaborativeWhiteboardBanner = "cc-collaborative-whiteboard-banner"
    /// v5 `collaborative-message-icon`: the collaborative bubble's 32 pt glyph beside the title,
    /// both types (`CometChatCollaborativeBubble.swift:83`). Not the 24 pt menu glyphs above.
    case collaborativeMessageIcon = "cc-collaborative-message-icon"
    /// v5 `copyButton` (`AIActionBarView`, `UIView+Extensions.swift:159-175`): the copy button under
    /// a finished AI assistant reply, drawn 25 × 25 (bubbles.md §4.15). Original colours.
    case copy = "cc-copy"
    /// v5 `error-icon`: the groups list's error state, 120 pt, with its own dark variant.
    /// Original colours (v5 `CometChatGroups.swift`:357).
    case errorState = "cc-error-state"
    /// v5 `groups-ban`: the Ban swipe action's glyph, 25 pt, template (the library's own art
    /// for what v5's members list asks a host app for as `ban_members`).
    case groupsBan = "cc-groups-ban"
    /// v5 `selected-option-image`: the scope sheet's chosen radio, 24 pt, original colours
    /// (v5 `ScopeChangeStyle.swift`:40).
    case optionSelected = "cc-option-selected"
    /// v5 `de-selected-option-image`: the scope sheet's other radios, 24 pt, template (:41).
    case optionDeselected = "cc-option-deselected"
    /// v5 `messages-emoji-keyboard-smileys`…`-flags`: the emoji keyboard's eight category tabs,
    /// 24 pt, template — tinted `iconTintSecondary`, the selected one `iconTintHighlight`
    /// (emojikeyboard/CometChatCore.md §1.3). Reached through `EmojiCategoryIcon`.
    case emojiSmileys = "cc-emoji-smileys"
    /// The `animals_and_nature` tab.
    case emojiAnimals = "cc-emoji-animals"
    /// The `food_and_drink` tab.
    case emojiFood = "cc-emoji-food"
    /// The `activity` tab.
    case emojiActivity = "cc-emoji-activity"
    /// The `travel_and_places` tab.
    case emojiTravel = "cc-emoji-travel"
    /// The `objects` tab.
    case emojiObjects = "cc-emoji-objects"
    /// The `symbols` tab — v5 showed the animals icon here (EK-V1, corrected).
    case emojiSymbols = "cc-emoji-symbols"
    /// The `flags` tab.
    case emojiFlags = "cc-emoji-flags"

    // §3.1 — v5, added by Saved Messages (batch plan §2.3; savedmessages/CometChatCore.md §8).
    /// v5 `bookmark`: the Saved Messages empty state, 120 pt, template, tinted `neutral300`
    /// (v5 `CometChatSavedMessages.swift:124`).
    case bookmark = "cc-bookmark"
    /// v5 `bookmark-add`: the Saved Messages trailing swipe's Unsave glyph, 24 pt, template
    /// (v5 `CometChatSavedMessages.swift:375`; SM-D17).
    case bookmarkAdd = "cc-bookmark-add"
    /// v5 `pinned-empty-icon`: the pinned-messages list's empty state, 120 pt, original colours
    /// (v5 `CometChatPinnedMessages.swift`:171).
    case pinnedEmpty = "cc-pinned-empty"
    /// v5 `empty-icon`: the AI assistant chat history's empty state, 120 pt, with its own dark
    /// variant. Original colours (v5 `CometChatAIAssistanceChatHistory.swift:258`).
    case emptyState = "cc-empty-state"

    // §3.1 — v5, added by calling.
    /// v5 sample app `missedCall` (`uikit-iOS/master-app/Assets.xcassets/missedCall.imageset`):
    /// the call log row's missed-call direction icon, 16 pt, template — tinted `error`
    /// (plans/ios-uikit-v6-calls/gaps.md CX8).
    case callMissed = "cc-call-missed"

    // §3.1 — v5, added by the notification feed.
    /// v5 `nothingHere` (`Shared/Resources/shared-assets.xcassets`): the notification feed's empty
    /// and error states, 120 pt, original colours (v5 `CometChatNotificationFeed.swift:117-127`).
    case nothingHere = "cc-nothing-here"

    /// Core's resource bundle — the catalog's home, shared with `Localizable.xcstrings`.
    public static let bundle: Bundle = .module

    /// The image, from ``bundle``, in the rendering its imageset declares.
    public var uiImage: UIImage {
        guard let image = UIImage(named: rawValue, in: Self.bundle, with: nil) else {
            assertionFailure("CometChat.xcassets has no \(rawValue)")
            return UIImage()
        }
        return image
    }

    /// How the imageset renders: `.alwaysOriginal` for the multicolour ones, template otherwise.
    public var renderingMode: UIImage.RenderingMode {
        switch self {
        case .stickerPlaceholder, .fileTypePdf, .fileTypeWord, .fileTypeXlsx, .fileTypePpt, .fileTypeZip,
             .fileTypeAudio, .fileTypeVideo, .fileTypeImage, .fileTypeText, .fileTypeLink, .fileTypeGeneric,
             .messagesError, .unsupported, .collaborativeDocumentBanner, .collaborativeWhiteboardBanner, .copy,
             .errorState, .optionSelected, .pinnedEmpty, .nothingHere, .emptyState:
            .alwaysOriginal
        default:
            .alwaysTemplate
        }
    }
}

extension ReceiptState {
    /// v5's receipt art for this state (`CometChatReceipt.swift:47-69`, `ReceiptStyle.swift:12-16`):
    /// wait, sent, delivered, read and error, drawn 16 × 16. In Core so every receipt in the Kit —
    /// the conversation row, the search row and the message list, on both toolkits — draws the
    /// same art. The conversation and search rows once drew SF Symbols from a parallel table
    /// (`symbolName`) and drifted from the message list (bug bash 1, #14). The error mark keeps
    /// its own colours (``CometChatAsset/renderingMode``).
    public var art: CometChatAsset {
        switch self {
        case .sending:   .messagesWait
        case .sent:      .messagesSent
        case .delivered: .messagesDelivered
        case .read:      .messagesRead
        case .failed:    .messagesError
        }
    }
}

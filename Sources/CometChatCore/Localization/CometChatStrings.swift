import Foundation

// Every user-facing string, in one place, resolved through the module bundle.
//
// Plan `LA0`: string catalogs plus a build check that fails on hardcoded
// user-facing strings. Trivial on day one; a cleanup campaign after forty
// components — which is why it belongs in P1, not P6.
//
// Keys mirror Android's `cometchat_*` naming so an integrator overriding strings
// on both platforms meets one vocabulary (master §5.4).

public enum CometChatStrings {
    static func s(_ key: String, _ fallback: String) -> String {
        String(localized: String.LocalizationValue(key), table: "Localizable",
               bundle: .module, comment: "")
            .isEmpty ? fallback : String(localized: String.LocalizationValue(key),
                                         table: "Localizable", bundle: .module, comment: "")
    }

    // Conversations
    public static var chats: String            { s("cometchat_chats", "Chats") }
    public static var search: String           { s("cometchat_search", "Search") }
    public static var newConversation: String  { s("cometchat_new_conversation", "New conversation") }
    public static var typing: String           { s("cometchat_typing", "typing…") }
    public static var messageDeleted: String   { s("cometchat_message_deleted", "This message was deleted") }
    public static var back: String            { s("cometchat_back", "Back") }

    /// Group typing. Separate keys rather than string concatenation — plural and
    /// name order are translator decisions, not ours.
    public static func typingOne(_ name: String) -> String {
        String(format: s("cometchat_typing_one", "%@ is typing…"), name)
    }
    public static func typingTwo(_ a: String, _ b: String) -> String {
        String(format: s("cometchat_typing_two", "%1$@ and %2$@ are typing…"), a, b)
    }
    public static func typingMany(_ name: String, _ others: Int) -> String {
        String(format: s("cometchat_typing_many", "%1$@ and %2$d others are typing…"), name, others)
    }

    /// "<sender>: <message>" on the preview line.
    public static func senderPrefixed(_ sender: String, _ message: String) -> String {
        String(format: s("cometchat_sender_prefixed", "%@: %@"), sender, message)
    }
    public static var delete: String           { s("cometchat_delete", "Delete") }
    public static var yesterday: String        { s("cometchat_yesterday", "Yesterday") }
    public static var select: String           { s("cometchat_select", "Select") }
    public static var deselect: String         { s("cometchat_deselect", "Deselect") }

    // Empty / error
    public static var noConversationsTitle: String    { s("cometchat_no_conversations_title", "No conversations yet") }
    public static var noConversationsSubtitle: String { s("cometchat_no_conversations_subtitle", "Start a chat to see it here") }
    public static var noResultsTitle: String          { s("cometchat_no_results_title", "No results") }
    public static func noResultsSubtitle(_ q: String) -> String {
        String(format: s("cometchat_no_results_subtitle", "Nothing matched “%@”"), q)
    }
    public static var errorTitle: String       { s("cometchat_error_title", "Couldn't load conversations") }
    public static var tryAgain: String         { s("cometchat_try_again", "Try again") }

    // Connection notices
    public static var reconnecting: String     { s("cometchat_reconnecting", "Reconnecting…") }
    public static var throttled: String        { s("cometchat_throttled", "Slowed down temporarily") }
    public static var offline: String          { s("cometchat_offline", "No connection") }

    // Gap
    public static var gapLabel: String         { s("cometchat_history_gap", "Some conversations may be missing") }
    public static var gapAccessibility: String { s("cometchat_history_gap_a11y", "Gap in history. Some conversations may be missing.") }

    // Accessibility
    public static var loadingConversations: String { s("cometchat_loading_conversations", "Loading conversations") }
    public static var loadingMore: String          { s("cometchat_loading_more", "Loading more conversations") }
    public static var searchConversations: String  { s("cometchat_search_conversations", "Search conversations") }
    public static var clearSearch: String          { s("cometchat_clear_search", "Clear search") }
    /// Interpolated rather than concatenated: word order differs by language, and
    /// "\(n) selected" hardcodes English's.
    public static func selectedCount(_ n: Int) -> String {
        String(format: s("cometchat_selected_count", "%d selected"), n)
    }
    public static func unreadCount(_ n: Int) -> String {
        String(format: s("cometchat_unread_count", "%d unread"), n)
    }
    public static var muted: String            { s("cometchat_muted", "muted") }

    // Mentions — Android `cometchat_notify_all` ("all" in English, not "Notify All") and
    // `cometchat_notify_everyone_in_this_group`, the mention-all label and info text.
    /// The mention-all label, "all" — `cometchat_notify_all`; the default `mentionAllLabelText`.
    public static var notifyAll: String { s("cometchat_notify_all", "all") }
    /// The mention-all suggestion's info text, "Notify everyone in this group" —
    /// `cometchat_notify_everyone_in_this_group`; the default `mentionAllInfoText`.
    public static var notifyEveryoneInThisGroup: String {
        s("cometchat_notify_everyone_in_this_group", "Notify everyone in this group")
    }

    // Users
    public static var users: String           { s("cometchat_users", "Users") }
    public static var online: String           { s("cometchat_online", "Online") }
    public static var offlineStatus: String    { s("cometchat_offline_status", "Offline") }
    public static var block: String            { s("cometchat_block", "Block") }
    public static var unblock: String          { s("cometchat_unblock", "Unblock") }
    public static var blocked: String          { s("cometchat_blocked", "Blocked") }
    public static var loadingUsers: String     { s("cometchat_loading_users", "Loading users") }
    public static var loadingMoreUsers: String { s("cometchat_loading_more_users", "Loading more users") }
    /// Section header read to VoiceOver — "Section A", not a bare letter.
    public static func usersSection(_ letter: String) -> String {
        String(format: s("cometchat_users_section", "Section %@"), letter)
    }

    // Message header — Android's keys (`cometchat_last_seen`, the two `_ago`
    // plurals, `cometchat_member(s)`), joined with a space as Android joins them.
    public static var lastSeen: String { s("cometchat_last_seen", "Last seen") }
    public static func lastSeenMinutesAgo(_ n: Int) -> String { plural("cometchat_last_seen_minutes_ago", n) }
    public static func lastSeenHoursAgo(_ n: Int) -> String { plural("cometchat_last_seen_hours_ago", n) }
    public static var member: String { s("cometchat_member", "Member") }
    public static var members: String { s("cometchat_members", "Members") }
    /// Compose's built-in last-seen words. Android hard-codes them in English;
    /// these keys exist only because LA0 forbids hard-coded strings, and ship
    /// English-only so every locale reads what Android shows.
    public static func headerDaysAgo(_ n: Int) -> String { plural("cometchat_header_days_ago", n) }
    public static func headerHoursAgo(_ n: Int) -> String { plural("cometchat_header_hours_ago", n) }
    public static func headerMinutesAgo(_ n: Int) -> String { plural("cometchat_header_minutes_ago", n) }
    public static var justNow: String { s("cometchat_just_now", "Just now") }

    /// A catalogue plural: the bundle hands back the format with its plural rules
    /// attached, and `localizedStringWithFormat` picks the variant for `n`.
    static func plural(_ key: String, _ n: Int) -> String {
        String.localizedStringWithFormat(
            Bundle.module.localizedString(forKey: key, value: nil, table: "Localizable"), n)
    }
    public static var aiAssistant: String      { s("cometchat_ai_assistant", "AI Assistant") }
    /// Spoken with a group's name — the badge itself is silent.
    public static var privateGroup: String     { s("cometchat_a11y_private_group", "Private Group") }
    public static var passwordGroup: String    { s("cometchat_a11y_protected_group", "Protected Group") }
    /// The call buttons' accessibility labels — Android's keys.
    public static var voiceCall: String { s("cometchat_a11y_voice_call", "Voice Call") }
    public static var videoCall: String { s("cometchat_a11y_video_call", "Video Call") }
    /// The header's ⋯ and AI buttons — Android's keys.
    public static var menu: String { s("cometchat_menu", "Menu") }
    public static var newChat: String { s("cometchat_a11y_new_chat", "New chat") }
    public static var chatHistory: String { s("cometchat_a11y_chat_history", "Chat history") }
    /// The UIKit header's built-in menu entry — Android's View-toolkit key.
    public static var pinnedMessages: String { s("cometchat_pinned_messages_header", "Pinned messages") }
    // Sticker keyboard — Compose's keys and English (stickerkeyboard.md §8).
    /// The sticker keyboard's empty-state title, "No Stickers Available" —
    /// `cometchat_no_stickers_available`.
    public static var noStickersAvailable: String {
        s("cometchat_no_stickers_available", "No Stickers Available")
    }
    /// The SwiftUI sticker keyboard's empty-state subtitle, "You don't have any stickers yet." —
    /// `cometchat_you_don_t_have_any_stickers_yet`.
    public static var youDontHaveAnyStickersYet: String {
        s("cometchat_you_don_t_have_any_stickers_yet", "You don't have any stickers yet.")
    }
    /// The SwiftUI sticker keyboard's error text —
    /// `cometchat_looks_like_something_went_wrong_n_please_try_again`. Android's
    /// text, line break and leading space included.
    public static var looksLikeSomethingWentWrongPleaseTryAgain: String {
        s("cometchat_looks_like_something_went_wrong_n_please_try_again",
          "Looks like something went wrong.\n Please try again.")
    }
    /// The sticker keyboard's error-state Retry button, "Retry" — `cometchat_retry`.
    public static var retry: String { s("cometchat_retry", "Retry") }
    /// The sticker keyboard's loading state, "Loading stickers, please wait" —
    /// `cometchat_a11y_loading_stickers_please_wait`.
    public static var a11yLoadingStickersPleaseWait: String {
        s("cometchat_a11y_loading_stickers_please_wait", "Loading stickers, please wait")
    }
    /// A sticker with no name in the SwiftUI grid, "Sticker" — `cometchat_a11y_sticker`.
    public static var a11ySticker: String { s("cometchat_a11y_sticker", "Sticker") }
    /// A SwiftUI sticker tab's label, "<name> sticker set" — `cometchat_a11y_sticker_set`. `name` is
    /// the set's name.
    public static func a11yStickerSet(_ name: String) -> String {
        String(format: s("cometchat_a11y_sticker_set", "%1$@ sticker set"), name)
    }
    // Create poll — Android's keys and translations (chatuikit-compose `values*/strings.xml`
    // at ff3d94b42), plus `cometchat_cancel` for v5's Cancel and the iOS-only
    // `cometchat_creating_poll`, which carries v5's `CREATING_POLL` translations for
    // v5's "Creating Poll…" alert (createpoll.md §5, §7).
    /// "Poll" — `cometchat_poll`. The attachment menu's poll item, the SwiftUI create-poll form's
    /// default title, and the UIKit reply preview's text for a poll.
    public static var poll: String                { s("cometchat_poll", "Poll") }
    /// The SwiftUI create-poll QUESTION section header, "Question" — `cometchat_question`.
    public static var question: String            { s("cometchat_question", "Question") }
    /// The SwiftUI create-poll question field's placeholder, "Ask question" — `cometchat_ask_question`.
    public static var askQuestion: String         { s("cometchat_ask_question", "Ask question") }
    /// The SwiftUI create-poll options section header, "Set the answers" — `cometchat_set_the_answers`.
    public static var setTheAnswers: String       { s("cometchat_set_the_answers", "Set the answers") }
    /// The SwiftUI create-poll option field's placeholder, "Add" — `cometchat_add`.
    public static var add: String                 { s("cometchat_add", "Add") }
    /// The SwiftUI create-poll Send button's title, "Send" — `cometchat_send`.
    public static var send: String                { s("cometchat_send", "Send") }
    /// "Cancel" — `cometchat_cancel`. The SwiftUI create-poll form's and the link dialog's Cancel button.
    public static var cancel: String              { s("cometchat_cancel", "Cancel") }
    /// "Go back" — `cometchat_go_back`. No view reads it.
    public static var goBack: String              { s("cometchat_go_back", "Go back") }
    /// "Drag to reorder" — `cometchat_drag_to_reorder`. No view reads it.
    public static var dragToReorder: String       { s("cometchat_drag_to_reorder", "Drag to reorder") }
    /// The SwiftUI create-poll progress overlay, "Creating Poll..." — `cometchat_creating_poll`
    /// (iOS-only; v5's `CREATING_POLL` translations).
    public static var creatingPoll: String        { s("cometchat_creating_poll", "Creating Poll...") }
    /// "Something went wrong." — `cometchat_something_went_wrong`. The UIKit composer's fallback
    /// when a collaborative call or poll creation fails with an empty error message.
    public static var somethingWentWrong: String  { s("cometchat_something_went_wrong", "Something went wrong.") }
    /// The SwiftUI create-poll back button, "Go back from create poll" —
    /// `cometchat_a11y_go_back_from_create_poll`.
    public static var a11yGoBackFromCreatePoll: String {
        s("cometchat_a11y_go_back_from_create_poll", "Go back from create poll")
    }
    /// The SwiftUI create-poll question field, "Poll question input" —
    /// `cometchat_a11y_poll_question_input`.
    public static var a11yPollQuestionInput: String { s("cometchat_a11y_poll_question_input", "Poll question input") }
    /// A SwiftUI create-poll option field, "Poll option <number>" — `cometchat_a11y_poll_option`.
    /// Android formats the 1-based row number into `%1$s`.
    public static func a11yPollOption(_ number: Int) -> String {
        String(format: s("cometchat_a11y_poll_option", "Poll option %1$@"), String(number))
    }
    /// A SwiftUI create-poll option's drag handle, "Drag handle for option <number>" —
    /// `cometchat_a11y_drag_handle_for_option`. `number` is the row's 1-based position.
    public static func a11yDragHandleForOption(_ number: Int) -> String {
        String(format: s("cometchat_a11y_drag_handle_for_option", "Drag handle for option %1$@"), String(number))
    }
    /// The SwiftUI create-poll Send button while submitting, "Creating poll, please wait" —
    /// `cometchat_a11y_creating_poll`.
    public static var a11yCreatingPoll: String     { s("cometchat_a11y_creating_poll", "Creating poll, please wait") }
    /// The SwiftUI create-poll enabled Send button, "Send poll" — `cometchat_a11y_send_poll`.
    public static var a11ySendPoll: String         { s("cometchat_a11y_send_poll", "Send poll") }
    /// The SwiftUI create-poll disabled Send button, "Send poll button disabled" —
    /// `cometchat_a11y_send_poll_disabled`.
    public static var a11ySendPollDisabled: String { s("cometchat_a11y_send_poll_disabled", "Send poll button disabled") }
    // Message composer — Android's keys (chatuikit-compose values*/strings.xml).
    /// The input's default placeholder, "Type your message…" —
    /// `cometchat_composer_place_holder_text`.
    public static var composerPlaceholder: String {
        s("cometchat_composer_place_holder_text", "Type your message…")
    }
    /// A code block's empty-state placeholder and accessibility label, "Enter code..." —
    /// `cometchat_composer_code_placeholder`.
    public static var composerCodePlaceholder: String {
        s("cometchat_composer_code_placeholder", "Enter code...")
    }
    /// The SwiftUI composer's accessibility label, "Message Composer" — `cometchat_a11y_message_composer`.
    public static var composerA11yLabel: String { s("cometchat_a11y_message_composer", "Message Composer") }
    /// The attachment button while the menu is closed, "Open attachments" —
    /// `cometchat_a11y_open_attachments`.
    public static var composerOpenAttachments: String { s("cometchat_a11y_open_attachments", "Open attachments") }
    /// The attachment button while the menu is open, "Close attachments" —
    /// `cometchat_a11y_close_attachments`.
    public static var composerCloseAttachments: String { s("cometchat_a11y_close_attachments", "Close attachments") }
    /// The sticker button while the keyboard is closed, "Open stickers" — `cometchat_a11y_open_stickers`.
    public static var composerOpenStickers: String { s("cometchat_a11y_open_stickers", "Open stickers") }
    /// The sticker button while the keyboard is open, "Close stickers" —
    /// `cometchat_a11y_close_stickers`.
    public static var composerCloseStickers: String { s("cometchat_a11y_close_stickers", "Close stickers") }
    /// "Shared a Sticker" — `cometchat_shared_sticker`. A sticker message's push-notification
    /// text — what the composer passes to the store's `sendStickerMessage` (MC:1916).
    public static var composerSharedSticker: String { s("cometchat_shared_sticker", "Shared a Sticker") }
    /// The microphone button, "Record voice message" — `cometchat_a11y_record_voice_message`.
    public static var composerRecordVoiceMessage: String {
        s("cometchat_a11y_record_voice_message", "Record voice message")
    }
    /// The formatting toggle while the toolbar is hidden, "Show formatting options" —
    /// `cometchat_a11y_show_formatting_options`.
    public static var composerShowFormatting: String {
        s("cometchat_a11y_show_formatting_options", "Show formatting options")
    }
    /// The formatting toggle while the toolbar is shown, "Hide formatting options" —
    /// `cometchat_a11y_hide_formatting_options`.
    public static var composerHideFormatting: String {
        s("cometchat_a11y_hide_formatting_options", "Hide formatting options")
    }
    /// The AI button, "AI Assistant" — `cometchat_a11y_ai_assistant`.
    public static var composerAIAssistant: String { s("cometchat_a11y_ai_assistant", "AI Assistant") }
    // The send button's descriptions — hard-coded English in Compose (SEND:84-88), so
    // iOS-only keys that ship English only.
    /// The send button when it can send, "Send message" — `cometchat_a11y_send_message`.
    public static var composerSendMessage: String { s("cometchat_a11y_send_message", "Send message") }
    /// The send button when disabled, "Send button disabled" — `cometchat_a11y_send_button_disabled`.
    public static var composerSendDisabled: String {
        s("cometchat_a11y_send_button_disabled", "Send button disabled")
    }
    /// The send button while an AI reply generates, "AI is generating" — `cometchat_a11y_ai_generating`.
    public static var composerAIGenerating: String { s("cometchat_a11y_ai_generating", "AI is generating") }
    // The suggestion list — Compose's keys (`CometChatSuggestionList.kt:144, 259`).
    /// The mention suggestion list, "Suggestion List" — `cometchat_a11y_suggestion_list`.
    public static var a11ySuggestionList: String { s("cometchat_a11y_suggestion_list", "Suggestion List") }
    /// A suggestion row, read to VoiceOver: "Suggestion: <name>" — `cometchat_a11y_suggestion`.
    /// `name` is the suggestion's display name.
    public static func a11ySuggestion(_ name: String) -> String {
        String(format: s("cometchat_a11y_suggestion", "Suggestion: %1$@"), name)
    }
    // Sticker keyboard, UIKit — Android's keys (stickerkeyboard.md §8); the shared ones
    // (`youDontHaveAnyStickersYet`, `looksLikeSomethingWentWrongPleaseTryAgain`) are above.
    /// A sticker cell with no name, read to VoiceOver (the View toolkit's key).
    public static var sticker: String          { s("cometchat_sticker", "Sticker") }
    /// The prefix of a UIKit sticker tab's label, "Sticker set: <name>" — `cometchat_sticker_set` (the
    /// View toolkit's key).
    public static var stickerSet: String       { s("cometchat_sticker_set", "Sticker set") }
    // The edit and reply previews — Android's keys (`DefaultEditPreview.kt:57, 154`;
    // `DefaultReplyPreview.kt:64, 212`).
    /// The SwiftUI edit preview's accessibility label, "Edit Preview" — `cometchat_a11y_edit_preview`.
    public static var composerEditPreview: String { s("cometchat_a11y_edit_preview", "Edit Preview") }
    /// The edit preview's close button, "Close edit preview" — `cometchat_a11y_close_edit_preview`.
    public static var composerCloseEditPreview: String {
        s("cometchat_a11y_close_edit_preview", "Close edit preview")
    }
    /// The SwiftUI reply preview's accessibility label, "Reply Preview" —
    /// `cometchat_a11y_reply_preview`.
    public static var composerReplyPreview: String { s("cometchat_a11y_reply_preview", "Reply Preview") }
    /// The reply preview's close button, "Close reply preview" —
    /// `cometchat_a11y_close_reply_preview`.
    public static var composerCloseReplyPreview: String {
        s("cometchat_a11y_close_reply_preview", "Close reply preview")
    }
    // The media kinds, for the reply preview's glyph, which VoiceOver cannot see — the
    // labels the mapper already uses (`DefaultReplyPreview.kt:121-124`).
    /// An image message's kind in the reply and edit previews, "Photo" — `cometchat_message_image`.
    public static var messageImage: String { s("cometchat_message_image", "Photo") }
    /// A video message's kind in the reply and edit previews, "Video" — `cometchat_message_video`.
    public static var messageVideo: String { s("cometchat_message_video", "Video") }
    /// An audio message's kind in the reply and edit previews, "Audio" — `cometchat_message_audio`.
    public static var messageAudio: String { s("cometchat_message_audio", "Audio") }
    /// A file message's kind in the reply and edit previews, "Document" — `cometchat_message_document`.
    public static var messageDocument: String { s("cometchat_message_document", "Document") }

    // Inline audio recorder — Android's keys (chatuikit-compose values*/strings.xml), read by
    // Compose's `CometChatInlineAudioRecorder` and `CometChatInlineAudioWaveform`.
    /// The recorder while recording, "Recording in progress, <time> elapsed" —
    /// `cometchat_a11y_recording_in_progress_elapsed`. `time` is the displayed time.
    public static func a11yRecordingInProgressElapsed(_ time: String) -> String {
        String(format: s("cometchat_a11y_recording_in_progress_elapsed", "Recording in progress, %1$@ elapsed"), time)
    }
    /// The recorder while paused, "Recording paused at <time>" — `cometchat_a11y_recording_paused_at`.
    /// `time` is the displayed time.
    public static func a11yRecordingPausedAt(_ time: String) -> String {
        String(format: s("cometchat_a11y_recording_paused_at", "Recording paused at %1$@"), time)
    }
    /// The recorder once stopped, "Recording complete, <time> duration" —
    /// `cometchat_a11y_recording_complete_duration`. `time` is the displayed time.
    public static func a11yRecordingCompleteDuration(_ time: String) -> String {
        String(format: s("cometchat_a11y_recording_complete_duration", "Recording complete, %1$@ duration"), time)
    }
    /// The recorder while playing back, "Playing recording, <time>" —
    /// `cometchat_a11y_playing_recording_time`. `time` is the displayed time.
    public static func a11yPlayingRecordingTime(_ time: String) -> String {
        String(format: s("cometchat_a11y_playing_recording_time", "Playing recording, %1$@"), time)
    }
    /// The recorder in its error state, "Recording error: <message>" —
    /// `cometchat_a11y_recording_error_msg`. `message` is the error text, empty if none.
    public static func a11yRecordingErrorMessage(_ message: String) -> String {
        String(format: s("cometchat_a11y_recording_error_msg", "Recording error: %1$@"), message)
    }
    /// The recorder when idle, "Audio recorder" — `cometchat_a11y_audio_recorder`.
    public static var a11yAudioRecorder: String { s("cometchat_a11y_audio_recorder", "Audio recorder") }
    /// The SwiftUI recorder's time display, "Duration: <time>" — `cometchat_a11y_duration`. `time` is
    /// the displayed time.
    public static func a11yDuration(_ time: String) -> String {
        String(format: s("cometchat_a11y_duration", "Duration: %1$@"), time)
    }
    /// The recorder's delete button, "Delete recording" — `cometchat_a11y_delete_recording`.
    public static var a11yDeleteRecording: String { s("cometchat_a11y_delete_recording", "Delete recording") }
    /// The recorder's play button, "Play recording" — `cometchat_a11y_play_recording`.
    public static var a11yPlayRecording: String { s("cometchat_a11y_play_recording", "Play recording") }
    /// The recorder's pause-playback button, "Pause playback" — `cometchat_a11y_pause_playback`.
    public static var a11yPausePlayback: String { s("cometchat_a11y_pause_playback", "Pause playback") }
    /// The recorder's recording indicator, "Recording in progress" —
    /// `cometchat_a11y_recording_in_progress`.
    public static var a11yRecordingInProgress: String {
        s("cometchat_a11y_recording_in_progress", "Recording in progress")
    }
    /// The recorder's pause-recording button, "Pause recording" — `cometchat_a11y_pause_recording`.
    public static var a11yPauseRecording: String { s("cometchat_a11y_pause_recording", "Pause recording") }
    /// The recorder's resume (mic) button, "Resume recording" — `cometchat_a11y_resume_recording`.
    public static var a11yResumeRecording: String { s("cometchat_a11y_resume_recording", "Resume recording") }
    /// The SwiftUI recorder's disabled mic, "Microphone (disabled)" —
    /// `cometchat_a11y_microphone_disabled`.
    public static var a11yMicrophoneDisabled: String {
        s("cometchat_a11y_microphone_disabled", "Microphone (disabled)")
    }
    /// The recorder's send button, "Send recording" — `cometchat_a11y_send_recording`.
    public static var a11ySendRecording: String { s("cometchat_a11y_send_recording", "Send recording") }
    /// The SwiftUI recorder's error row, "Error: <message>" — `cometchat_a11y_error`. `message` is the
    /// error text.
    public static func a11yError(_ message: String) -> String {
        String(format: s("cometchat_a11y_error", "Error: %1$@"), message)
    }
    /// The SwiftUI recorder's error-row retry button, "Retry" — `cometchat_a11y_retry`.
    public static var a11yRetry: String { s("cometchat_a11y_retry", "Retry") }
    /// The SwiftUI recorder's waveform while recording, "Audio waveform showing recording
    /// amplitude" — `cometchat_a11y_waveform_recording_amplitude`.
    public static var a11yWaveformRecordingAmplitude: String {
        s("cometchat_a11y_waveform_recording_amplitude", "Audio waveform showing recording amplitude")
    }
    /// The SwiftUI recorder's waveform while playing, "Audio waveform showing playback
    /// progress" — `cometchat_a11y_waveform_playback_progress`.
    public static var a11yWaveformPlaybackProgress: String {
        s("cometchat_a11y_waveform_playback_progress", "Audio waveform showing playback progress")
    }
    /// The recorder's waveform, "Audio waveform" — `cometchat_a11y_audio_waveform`. In SwiftUI, only
    /// when neither recording nor playing.
    public static var a11yAudioWaveform: String { s("cometchat_a11y_audio_waveform", "Audio waveform") }
    // The error row's visible copy — hard-coded English in Compose (CIAR:379, 935), so
    // iOS-only keys that ship English only (android-bugs #73).
    /// The SwiftUI recorder's visible retry text, "Retry" — `cometchat_inline_audio_recorder_retry`.
    public static var inlineAudioRecorderRetry: String { s("cometchat_inline_audio_recorder_retry", "Retry") }
    /// The SwiftUI recorder's error text when the error has no message, "Unknown error" —
    /// `cometchat_inline_audio_recorder_unknown_error`.
    public static var inlineAudioRecorderUnknownError: String {
        s("cometchat_inline_audio_recorder_unknown_error", "Unknown error")
    }
    // Media viewers (imageviewer.md §10). Android's keys and translations.
    /// The viewed image. Android `cometchat_a11y_image_preview`.
    public static var imagePreview: String       { s("cometchat_a11y_image_preview", "Image preview") }
    /// The viewer's close control. Android `cometchat_a11y_back`.
    public static var backAccessibility: String  { s("cometchat_a11y_back", "Back") }
    /// The bar's download (Compose). Android `cometchat_a11y_download`.
    public static var downloadAccessibility: String { s("cometchat_a11y_download", "Download") }
    /// The bar's share (Compose). Android `cometchat_a11y_share`.
    public static var shareAccessibility: String { s("cometchat_a11y_share", "Share") }
    /// The toast when a download is queued. Android `cometchat_downloading`.
    public static var downloading: String        { s("cometchat_downloading", "Downloading") }
    /// Android `cometchat_no_preview_available`.
    public static var noPreviewAvailable: String { s("cometchat_no_preview_available", "No preview available") }
    /// Android `cometchat_no_preview_subtitle`.
    public static var noPreviewSubtitle: String  { s("cometchat_no_preview_subtitle", "This file type isn't supported for preview.") }
    /// The no-preview page's button, and the Kotlin bar's download. Android `cometchat_download`.
    public static var download: String           { s("cometchat_download", "Download") }
    /// The Kotlin bar's share. Android `cometchat_share`.
    public static var share: String              { s("cometchat_share", "Share") }
    /// The video's play / pause. v5's `a11y_play_pause`.
    public static var playPause: String          { s("a11y_play_pause", "Play or pause") }
    /// Back 5 s. iOS-only: Android's text is the framework `MediaController`'s.
    public static var rewind: String             { s("cometchat_a11y_rewind", "Rewind") }
    /// Forward 15 s. iOS-only, as `rewind`.
    public static var fastForward: String        { s("cometchat_a11y_fast_forward", "Fast forward") }
    /// The framework `VideoView`'s error dialog. iOS-only, as `rewind`.
    public static var cantPlayVideo: String      { s("cometchat_cant_play_video", "Can't play this video.") }
    /// The error dialog's button. v5's `OK`.
    public static var ok: String                 { s("OK", "OK") }
}

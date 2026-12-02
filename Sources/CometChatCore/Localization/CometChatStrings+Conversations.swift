import Foundation

// The conversation list's strings — Android's keys and translations
// (`chatuikit-compose/src/main/res/values*/strings.xml` at ff3d94b42), imported with
// `scripts/import-android-strings.py`. A file of its own so the component's work does not
// collide in `CometChatStrings.swift`, which still carries the pre-parity invented keys the
// later steps replace (conversations plan §6, gaps.md §F).
//
// Android cites are to the Compose sources unless a name says otherwise; where the Kotlin
// View toolkit reaches the same text by concatenating atoms rather than formatting one key,
// the key here is Compose's and the output is identical (gaps.md B19).

// MARK: - Last-message preview (gaps.md §B)

extension CometChatStrings {
    /// No last message — "Tap to start conversation" (`cometchat_start_conv_hint`, CU:43). B1.
    public static var startConversationHint: String {
        s("cometchat_start_conv_hint", "Tap to start conversation")
    }
    /// An interactive message's preview — "This message type is not supported"
    /// (`cometchat_this_message_type_is_not_supported`, CU:59). B14.
    public static var messageTypeNotSupported: String {
        s("cometchat_this_message_type_is_not_supported", "This message type is not supported")
    }
    /// An AI agent message's preview — "AI agent message" (`cometchat_ai_agent_message`, CU:169). B13.
    public static var aiAgentMessage: String { s("cometchat_ai_agent_message", "AI agent message") }
    /// A GIF's preview label — "GIF" (`cometchat_message_gif`, CU:188). B5.
    public static var messageGif: String { s("cometchat_message_gif", "GIF") }
    /// A poll's preview label — "Poll" (`cometchat_message_poll`, CU:208). B7.
    public static var messagePoll: String { s("cometchat_message_poll", "Poll") }
    /// A collaborative document's preview label — "Collaborative Document"
    /// (`cometchat_message_collaborative_document`, CU:211). B7.
    public static var messageCollaborativeDocument: String {
        s("cometchat_message_collaborative_document", "Collaborative Document")
    }
    /// A collaborative whiteboard's preview label — "Collaborative Whiteboard"
    /// (`cometchat_message_collaborative_whiteboard`, CU:212). B7.
    public static var messageCollaborativeWhiteboard: String {
        s("cometchat_message_collaborative_whiteboard", "Collaborative Whiteboard")
    }
}

// MARK: - Meeting and group-action previews (gaps.md B8, B10)

extension CometChatStrings {
    /// A meeting I started — "%@ have Initiated a Group Call"
    /// (`cometchat_meeting_initiated_by_you`, CU:223). Android passes `cometchat_you` ("You")
    /// as the placeholder. B8.
    public static func meetingInitiatedByYou(_ who: String) -> String {
        String(format: s("cometchat_meeting_initiated_by_you", "%@ have Initiated a Group Call"), who)
    }
    /// A meeting someone else started — "%@ has Initiated Group Call"
    /// (`cometchat_meeting_initiated_by_others`, CU:229). B8.
    public static func meetingInitiatedByOthers(_ who: String) -> String {
        String(format: s("cometchat_meeting_initiated_by_others", "%@ has Initiated Group Call"), who)
    }

    // The group-action atoms. Android concatenates them with the member names and a space
    // (`"{by} {verb}"`, `"{by} {verb} {on}"`, `"{by} made {on} {scope}"` — CU:249–274); the
    // mapper joins them the same way rather than owning sentence templates Android has not
    // translated.
    /// "joined" — `cometchat_joined` (CU:249). B10.
    public static var actionJoined: String { s("cometchat_joined", "joined") }
    /// "left" — `cometchat_left` (CU:252). B10.
    public static var actionLeft: String { s("cometchat_left", "left") }
    /// "kicked" — `cometchat_kicked_by` (CU:255). B10.
    public static var actionKicked: String { s("cometchat_kicked_by", "kicked") }
    /// "Banned" — `cometchat_banned` (CU:258). B10.
    public static var actionBanned: String { s("cometchat_banned", "Banned") }
    /// "Unban" — `cometchat_unban` (CU:261). B10.
    public static var actionUnbanned: String { s("cometchat_unban", "Unban") }
    /// "added" — `cometchat_added` (CU:264). B10.
    public static var actionAdded: String { s("cometchat_added", "added") }
    /// "made" — `cometchat_made` (CU:274), as in "{by} made {on} {scope}". B10.
    public static var actionMade: String { s("cometchat_made", "made") }
    /// The ADMIN scope's word — "Admin" (`cometchat_admin`, CU:270). B10.
    public static var scopeAdmin: String { s("cometchat_admin", "Admin") }
    /// The MODERATOR scope's word — "Moderator" (`cometchat_moderator`, CU:269). B10.
    public static var scopeModerator: String { s("cometchat_moderator", "Moderator") }
    /// The PARTICIPANT scope's word — "Participant" (`cometchat_participant`, CU:271). B10.
    public static var scopeParticipant: String { s("cometchat_participant", "Participant") }
}

// MARK: - Call previews (gaps.md B9 — `CallsUtils.getCallStatus`, CallsUtils.kt:90–131)

extension CometChatStrings {
    /// "Call" — `cometchat_call`. The noun every call status is built around (CallsUtils:97–129).
    public static var call: String { s("cometchat_call", "Call") }
    /// "Outgoing" — `cometchat_outgoing`, as in "Outgoing Call" (CallsUtils:97).
    public static var callOutgoing: String { s("cometchat_outgoing", "Outgoing") }
    /// "Incoming" — `cometchat_incoming`, as in "Incoming Call" (CallsUtils:99).
    public static var callIncoming: String { s("cometchat_incoming", "Incoming") }
    /// "accepted" — `cometchat_accepted`, as in "Call accepted" (CallsUtils:103).
    public static var callAccepted: String { s("cometchat_accepted", "accepted") }
    /// "Ended" — `cometchat_ended`, as in "Call Ended" (CallsUtils:106).
    public static var callEnded: String { s("cometchat_ended", "Ended") }
    /// "unanswered" — `cometchat_unanswered`, as in "Call unanswered" (CallsUtils:110).
    public static var callUnanswered: String { s("cometchat_unanswered", "unanswered") }
    /// "Missed" — `cometchat_missed_call`, as in "Missed Call" (CallsUtils:112, :119, :129).
    public static var callMissed: String { s("cometchat_missed_call", "Missed") }
    /// "Cancelled" — `cometchat_cancel_call`, as in "Call Cancelled" (CallsUtils:117).
    public static var callCancelled: String { s("cometchat_cancel_call", "Cancelled") }
    /// "Rejected" — `cometchat_rejected_call`, as in "Call Rejected" (CallsUtils:123).
    public static var callRejected: String { s("cometchat_rejected_call", "Rejected") }
    /// "Busy" — `cometchat_busy_call`, as in "Call Busy" (CallsUtils:127).
    public static var callBusy: String { s("cometchat_busy_call", "Busy") }
}

// MARK: - Typing (gaps.md B19)

extension CometChatStrings {
    /// One member typing in a group — "%1$@ is typing…" (`cometchat_is_typing`, CLI:227). The
    /// View toolkit reaches the same text as `"{name} " + "is typing…"` (KLI:1008).
    public static func conversationTyping(_ name: String) -> String {
        String(format: s("cometchat_is_typing", "%1$@ is typing…"), name)
    }
    /// Several members typing in a group — "%1$d people are typing…" (`cometchat_are_typing`,
    /// CLI:231). The View toolkit reaches the same text as `"{n} " +
    /// `cometchat_users_are_typing` ("people are typing…") (KLI:1011).
    public static func conversationsTyping(_ count: Int) -> String {
        String(format: s("cometchat_are_typing", "%1$d people are typing…"), count)
    }
}

extension CometChatStrings {
    /// The bold `"<name>: "` in front of a group message's preview.
    ///
    /// Android builds it as `name + ": "` (CU:127–131), so the colon and the space are part of
    /// the prefix rather than a separator the row owns — which is what lets the whole prefix be
    /// one bold run. The format string keeps the punctuation a translator's decision: CJK uses
    /// a full-width colon.
    public static func senderPrefix(_ name: String) -> String {
        String(format: s("cometchat_conversation_sender_prefix", "%1$@: "), name)
    }

    /// The row's typing line, by Android's rule (CLI:215–234 and KLI:996–1015, which agree).
    ///
    /// A 1:1 row says "Typing…" — the title already names the only person it could be. A group
    /// row names a single typist and counts several; it never lists two names, so v6's
    /// "Alice and Bob are typing…" is gone (android-bugs C8).
    public static func conversationTypingText(users: [ChatUser], isGroup: Bool) -> String {
        guard isGroup, !users.isEmpty else { return typing }
        if users.count == 1 { return conversationTyping(users[0].name) }
        return conversationsTyping(users.count)
    }
}

// MARK: - States, delete and pin (gaps.md G15, G5, G4)

extension CometChatStrings {
    /// The empty state's title — "No Conversations Yet"
    /// (`cometchat_empty_conversations_title`, C:322).
    public static var emptyConversationsTitle: String {
        s("cometchat_empty_conversations_title", "No Conversations Yet")
    }
    /// The empty state's subtitle, Android's line break included — "Start a new chat or invite
    /// others to join the\nconversation." (`cometchat_empty_conversations_subtitle`, C:323).
    public static var emptyConversationsSubtitle: String {
        s("cometchat_empty_conversations_subtitle",
          "Start a new chat or invite others to join the\nconversation.")
    }
    /// The error state's title — "Oops!" (`cometchat_error_conversations_title`, C:333).
    public static var errorConversationsTitle: String {
        s("cometchat_error_conversations_title", "Oops!")
    }
    /// The error state's subtitle — "Something went wrong. Please try again."
    /// (`cometchat_something_went_wrong_please_try_again`, C:334). Android shows this rather
    /// than the exception's own text, which can name an operation the user did not attempt.
    public static var somethingWentWrongPleaseTryAgain: String {
        s("cometchat_something_went_wrong_please_try_again",
          "Something went wrong. Please try again.")
    }

    /// The delete confirmation's title — "Delete this conversation?"
    /// (`cometchat_conversation_delete_message_title`, C:405).
    public static var deleteConversationTitle: String {
        s("cometchat_conversation_delete_message_title", "Delete this conversation?")
    }
    /// The delete confirmation's message (`cometchat_conversation_delete_message_subtitle`, C:406).
    public static var deleteConversationMessage: String {
        s("cometchat_conversation_delete_message_subtitle",
          "Are you sure you want to delete this conversation? This action cannot be undone.")
    }
    /// A failed delete — "Unable to delete conversation" (`cometchat_conversation_delete_error`,
    /// the View toolkit's K:680; Compose shows no message).
    public static var deleteConversationError: String {
        s("cometchat_conversation_delete_error", "Unable to delete conversation")
    }

    /// The pin menu item — "Pin conversation" (`cometchat_pin_conversation`, CLC:342).
    public static var pinConversation: String { s("cometchat_pin_conversation", "Pin conversation") }
    /// The unpin menu item — "Unpin conversation" (`cometchat_unpin_conversation`, CLC:341).
    public static var unpinConversation: String {
        s("cometchat_unpin_conversation", "Unpin conversation")
    }
    /// The unpin confirmation's title — "Unpin Conversation"
    /// (`cometchat_unpin_conversation_confirm_title`, C:427).
    public static var unpinConversationConfirmTitle: String {
        s("cometchat_unpin_conversation_confirm_title", "Unpin Conversation")
    }
    /// The unpin confirmation's message — "Do you want to unpin this conversation?"
    /// (`cometchat_unpin_conversation_confirm_body`, C:428).
    public static var unpinConversationConfirmBody: String {
        s("cometchat_unpin_conversation_confirm_body", "Do you want to unpin this conversation?")
    }
    /// The unpin confirmation's confirming button — "Unpin" (`cometchat_unpin`, C:429).
    public static var unpin: String { s("cometchat_unpin", "Unpin") }
    /// The pin glyph's accessibility label — "Pinned" (`cometchat_pinned`, CLI:394).
    public static var pinned: String { s("cometchat_pinned", "Pinned") }
    /// The pin-limit notice — "You can only pin %1$d chats. Unpin one to pin another."
    /// (`cometchat_pin_conversation_limit_reached`, C:455). `limit` comes from the SDK error's
    /// `errorParams["limit"]`.
    public static func pinConversationLimitReached(_ limit: Int) -> String {
        String(format: s("cometchat_pin_conversation_limit_reached",
                         "You can only pin %1$d chats. Unpin one to pin another."), limit)
    }
}

// MARK: - Badge and accessibility (gaps.md B18, G26)

extension CometChatStrings {
    /// The unread badge's text above the cap — "999+" (`cometchat_unread_message_count_max`). B18.
    public static var unreadMessageCountMax: String {
        s("cometchat_unread_message_count_max", "999+")
    }
    /// The row's unread clause — "%1$d unread messages" (`cometchat_unread_messages`, CLI:571).
    public static func unreadMessages(_ count: Int) -> String {
        String(format: s("cometchat_unread_messages", "%1$d unread messages"), count)
    }
    /// The list's accessibility label — "Conversation list with %1$d conversations"
    /// (`cometchat_conversation_list_description`, CLC:148).
    public static func conversationListDescription(_ count: Int) -> String {
        String(format: s("cometchat_conversation_list_description",
                         "Conversation list with %1$d conversations"), count)
    }
    /// A selected row's state description — "Selected" (`cometchat_selected`, CLI:432).
    public static var selectedState: String { s("cometchat_selected", "Selected") }
    /// An unselected row's state description — "Not selected" (`cometchat_not_selected`, CLI:434).
    public static var notSelectedState: String { s("cometchat_not_selected", "Not selected") }
    /// A row's label in selection mode — "%1$@, %2$@" of name and state
    /// (`cometchat_a11y_item_with_state`, CLI:437).
    public static func a11yItemWithState(_ name: String, _ state: String) -> String {
        String(format: s("cometchat_a11y_item_with_state", "%1$@, %2$@"), name, state)
    }
    /// The selection toolbar's submit button — "Submit selection of %1$@ conversations"
    /// (`cometchat_a11y_submit_selection_of_conversations`, C:505). Android passes the count as
    /// a string.
    public static func a11ySubmitSelectionOfConversations(_ count: Int) -> String {
        String(format: s("cometchat_a11y_submit_selection_of_conversations",
                         "Submit selection of %1$@ conversations"), "\(count)")
    }
}

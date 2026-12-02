import Foundation

// Calling's strings (plans/ios-uikit-v6-calls/gaps.md §F). Three sources:
//
// * **Android** at ff3d94b42, the Kotlin View toolkit (`--module chatuikit-kotlin`), imported
//   with `scripts/import-android-strings.py` — the Call Logs screen and the outgoing call.
// * **iOS v5** at origin/master-v5, imported with `scripts/import-v5-strings.py` under
//   `cometchat_v5_*` keys — the Call Log details screen, which Android's Kit does not have.
// * **None.** Four outgoing-call lines exist in no Kit (plan D14). They are English-only in
//   the catalog until translated; `CallsStringsTests` lists them so that stays visible.
//
// Reused, not repeated here: `callIncoming`, `callOutgoing`, `callMissed`
// (CometChatStrings+Conversations.swift), `retry` (CometChatStrings.swift).
//
// Cites: KL — Android's `cometchat_call_logs.xml`; K — its `CometChatCallLogs.kt`;
// KO — `CometChatOutgoingCall.kt`; V5D — v5's sample-app call details screen.

// MARK: - Call Logs

extension CometChatStrings {
    /// The screen's title — "Calls" (`cometchat_call_logs_title`, KL:15).
    public static var callLogsTitle: String { s("cometchat_call_logs_title", "Calls") }
    /// The empty state's title (`cometchat_call_logs_empty_title`, KL:42).
    public static var callLogsEmptyTitle: String {
        s("cometchat_call_logs_empty_title", "No Call Logs Yet")
    }
    /// The empty state's subtitle (`cometchat_call_logs_empty_subtitle`, KL:50).
    public static var callLogsEmptySubtitle: String {
        s("cometchat_call_logs_empty_subtitle",
          "Make or receive calls to see your call history listed here")
    }
    /// The error state's title — "Oops!" (`cometchat_call_logs_error_title`, KL:77).
    public static var callLogsErrorTitle: String { s("cometchat_call_logs_error_title", "Oops!") }
    /// The error state's subtitle (`cometchat_call_logs_error_subtitle`, KL:85).
    public static var callLogsErrorSubtitle: String {
        s("cometchat_call_logs_error_subtitle", "Looks like something went wrong. Please try again.")
    }
    /// Announced while the first page loads (`cometchat_loading_call_logs`, K:448).
    public static var a11yLoadingCallLogs: String {
        s("cometchat_loading_call_logs", "Loading call logs")
    }
    /// Announced for the empty state (`cometchat_no_call_logs`, K:483).
    public static var a11yNoCallLogs: String { s("cometchat_no_call_logs", "No call logs") }
    /// Announced for the error state (`cometchat_error_loading_call_logs`, K:501).
    public static var a11yErrorLoadingCallLogs: String {
        s("cometchat_error_loading_call_logs", "Error loading call logs")
    }
    /// The row's trailing button — v5's label (`a11y_call_back` on master-v5).
    public static var a11yCallBack: String { s("cometchat_v5_a11y_call_back", "Call back") }
}

// MARK: - Outgoing call

extension CometChatStrings {
    /// "Calling…" — the string Android defines and does not use (KSTR:460; ledger CA33).
    public static var outgoingCallCalling: String {
        s("cometchat_outgoing_call_calling", "Calling…")
    }
    /// The callee's device is ringing. No Kit source (plan D14).
    public static var outgoingCallRinging: String { s("cometchat_call_ringing", "Ringing…") }
    /// The ring window ran out. No Kit source (plan D14).
    public static var outgoingCallNoAnswer: String { s("cometchat_call_no_answer", "No answer") }
    /// The call could not be placed. No Kit source (plan D14).
    public static var outgoingCallFailed: String { s("cometchat_call_failed", "Call failed") }
    /// The far side ended the call while it rang. No Kit source (plan D14).
    public static var outgoingCallEnded: String { s("cometchat_call_ended_status", "Call ended") }
    /// The end button's accessibility label (`cometchat_end_call_button`, KO:304).
    public static var a11yEndCall: String { s("cometchat_end_call_button", "End call") }
    /// The call screen once joined (`cometchat_a11y_ongoing_call`, Compose; WS-07 OG-9).
    package static var a11yOngoingCall: String { s("cometchat_a11y_ongoing_call", "Ongoing call") }
    /// The call screen's spinner (`cometchat_a11y_connecting_to_call`, Compose; WS-07 OG-9).
    package static var a11yConnectingToCall: String {
        s("cometchat_a11y_connecting_to_call", "Connecting to call")
    }
}

// MARK: - Call Log details (v5's words; Android's Kit has no such screen)

extension CometChatStrings {
    /// The screen's title — "Call Detail" (V5D, `CALL_DETAIL`).
    public static var callLogDetailTitle: String { s("cometchat_v5_call_detail", "Call Detail") }
    public static var callLogParticipants: String { s("cometchat_v5_participants", "Participants") }
    public static var callLogRecording: String { s("cometchat_v5_recording", "Recording") }
    public static var callLogHistory: String { s("cometchat_v5_history", "History") }
    public static var callLogNoRecordingsTitle: String {
        s("cometchat_v5_no_call_recordings", "No Call Recordings")
    }
    public static var callLogNoRecordingsSubtitle: String {
        s("cometchat_v5_record_call_message", "Record a call to see call recordings listed here.")
    }
}

import Foundation

// The flag-message dialog's strings (report/CometChatCore.md §7) — Android's keys and Android's
// English (batch §6.1 C3), imported into all 19 locales with
// `scripts/import-android-strings.py --ref fd4ae7b16`. Ten new keys; `cometchat_report` is the
// existing `optionReport`, reused for the title and the Report button as Android reuses it.
//
// Not imported (android-bugs.md K-15): `cometchat_report_message_title`,
// `cometchat_report_a_message`, `cometchat_report_button_report`,
// `cometchat_report_success_message`, `cometchat_flag_message_success`,
// `cometchat_unable_to_flag_message` — unused on Android; success is silent (RP-D4).

extension CometChatStrings {

    /// "Report" — the dialog's title and its Report button; `cometchat_report`, the same key
    /// as the option (CD `:186`, `:334`).
    public static var reportTitle: String { optionReport }

    /// "Report this chat if it goes against our Community Standards. We won't tell the account
    /// you reported them." — `cometchat_report_message_description` (CD `:206`).
    public static var reportDescription: String {
        s("cometchat_report_message_description",
          "Report this chat if it goes against our Community Standards. We won't tell the account you reported them.")
    }

    /// "Reason" — `cometchat_report_reason_label` (CD `:249`). Joined with
    /// ``reportOptionalLabel`` into v5's one label.
    public static var reportReasonLabel: String { s("cometchat_report_reason_label", "Reason") }

    /// "(Optional)" — `cometchat_report_optional_label` (CD `:255`).
    public static var reportOptionalLabel: String { s("cometchat_report_optional_label", "(Optional)") }

    /// "Provide additional context for your report…" — the remark field's placeholder,
    /// `cometchat_report_remark_hint` (CD `:284`).
    public static var reportRemarkHint: String {
        s("cometchat_report_remark_hint", "Provide additional context for your report…")
    }

    /// "Failed to report message" — the error line, `cometchat_report_error_message` (CD `:301`).
    public static var reportErrorMessage: String {
        s("cometchat_report_error_message", "Failed to report message")
    }

    /// "Spam / Unwanted Content" — the `spam` reason, `cometchat_flag_reason_spam` (CD `:129`).
    public static var flagReasonSpam: String { s("cometchat_flag_reason_spam", "Spam / Unwanted Content") }

    /// "Sexual Content" — the `sexual` reason, `cometchat_flag_reason_sexual` (CD `:130`).
    public static var flagReasonSexual: String { s("cometchat_flag_reason_sexual", "Sexual Content") }

    /// "Harassment / Bullying" — the `harassment` reason, `cometchat_flag_reason_harassment` (CD `:131`).
    public static var flagReasonHarassment: String {
        s("cometchat_flag_reason_harassment", "Harassment / Bullying")
    }

    /// "Flag Message Dialog" — the card's accessibility label,
    /// `cometchat_a11y_flag_message_dialog` (CD `:162`).
    public static var a11yFlagMessageDialog: String {
        s("cometchat_a11y_flag_message_dialog", "Flag Message Dialog")
    }

    /// "Close" — the X's accessibility label, `cometchat_a11y_close` (CD `:196`).
    public static var a11yClose: String { s("cometchat_a11y_close", "Close") }
}

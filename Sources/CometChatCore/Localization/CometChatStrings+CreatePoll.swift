import Foundation

// The create-poll form's strings (createpoll.md §7). Android's keys and
// translations at `ff3d94b42`; the accessibility labels are Compose's, which
// the UIKit toolkit also uses because the View toolkit sets none (plan.md E5).
// `cometchat_creating_poll` is iOS-only — v5's "Creating Poll…" progress alert,
// carrying v5's `CREATING_POLL` translations.

extension CometChatStrings {

    /// The UIKit create-poll form's strings — the View toolkit's set, with Compose's
    /// accessibility labels.
    ///
    /// It differs from the flat create-poll accessors the SwiftUI form reads: `options`
    /// (`cometchat_options`) heads the options section, and the error banner's placeholder is
    /// `somethingWentWrongPleaseTryAgain`.
    public enum CreatePoll {
        /// The default title, "Poll" — `cometchat_poll`.
        public static var title: String         { CometChatStrings.s("cometchat_poll", "Poll") }
        /// The QUESTION section header, "Question" — `cometchat_question`.
        public static var question: String      { CometChatStrings.s("cometchat_question", "Question") }
        /// The question field's placeholder, "Ask question" — `cometchat_ask_question`.
        public static var askQuestion: String   { CometChatStrings.s("cometchat_ask_question", "Ask question") }
        /// The OPTIONS section header, "Options" — `cometchat_options` (the View toolkit's key).
        public static var options: String       { CometChatStrings.s("cometchat_options", "Options") }
        /// An option field's placeholder, "Add" — `cometchat_add`.
        public static var add: String           { CometChatStrings.s("cometchat_add", "Add") }
        /// The Send button's title, "Send" — `cometchat_send`.
        public static var send: String          { CometChatStrings.s("cometchat_send", "Send") }
        /// The Cancel button's title, "Cancel" — `cometchat_cancel`.
        public static var cancel: String        { CometChatStrings.s("cometchat_cancel", "Cancel") }
        /// The error banner's placeholder text, before `set(errorMessage:)`, "Something went wrong.
        /// Please try again." — `cometchat_something_went_wrong_please_try_again`.
        public static var somethingWentWrongPleaseTryAgain: String {
            CometChatStrings.s("cometchat_something_went_wrong_please_try_again", "Something went wrong. Please try again.")
        }
        /// The progress alert's message, "Creating Poll..." — `cometchat_creating_poll`. iOS-only: v5's
        /// progress alert.
        public static var creatingPoll: String  { CometChatStrings.s("cometchat_creating_poll", "Creating Poll...") }

        // Accessibility (Compose's labels). `goBack` and `dragToReorder` are
        // `CometChatStrings.goBack` / `.dragToReorder`.
        public static var a11yGoBackFromCreatePoll: String {
            CometChatStrings.s("cometchat_a11y_go_back_from_create_poll", "Go back from create poll")
        }
        /// The question field's accessibility label, "Poll question input" —
        /// `cometchat_a11y_poll_question_input`.
        public static var a11yPollQuestionInput: String {
            CometChatStrings.s("cometchat_a11y_poll_question_input", "Poll question input")
        }
        /// An option field's accessibility label, "Poll option <number>" — `cometchat_a11y_poll_option`.
        /// `number` is the row's 1-based position, as Compose passes `index + 1`.
        public static func a11yPollOption(_ number: Int) -> String {
            String(format: CometChatStrings.s("cometchat_a11y_poll_option", "Poll option %1$@"), "\(number)")
        }
        /// An option's reorder handle, "Drag handle for option <number>" —
        /// `cometchat_a11y_drag_handle_for_option`. `number` is the row's 1-based position.
        public static func a11yDragHandleForOption(_ number: Int) -> String {
            String(format: CometChatStrings.s("cometchat_a11y_drag_handle_for_option", "Drag handle for option %1$@"), "\(number)")
        }
        /// The Send button and progress indicator while submitting, "Creating poll, please wait" —
        /// `cometchat_a11y_creating_poll`.
        public static var a11yCreatingPoll: String {
            CometChatStrings.s("cometchat_a11y_creating_poll", "Creating poll, please wait")
        }
        /// The enabled Send button's accessibility label, "Send poll" — `cometchat_a11y_send_poll`.
        public static var a11ySendPoll: String  { CometChatStrings.s("cometchat_a11y_send_poll", "Send poll") }
        /// The disabled Send button's accessibility label, "Send poll button disabled" —
        /// `cometchat_a11y_send_poll_disabled`.
        public static var a11ySendPollDisabled: String {
            CometChatStrings.s("cometchat_a11y_send_poll_disabled", "Send poll button disabled")
        }
    }
}

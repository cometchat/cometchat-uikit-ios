import Foundation

// The poll bubble's strings (bubbles.md §4.11, B9) — Android's keys and translations
// (chatuikit-compose `values*/strings.xml` at ff3d94b42), imported with
// `scripts/import-android-strings.py`. A file of its own so the list's parallel branches do not
// collide. Compose passes the percent and the count as `%s` strings (`CometChatPollBubble.kt:355`),
// so they are formatted here as text too.

extension CometChatStrings {
    /// A poll whose `customData` cannot be read — `cometchat_unable_to_load_poll`
    /// (`CometChatPollBubble.kt:585`).
    public static var pollUnavailable: String { s("cometchat_unable_to_load_poll", "Unable to load poll") }
    /// The bubble, read aloud: "Poll: <question>" — `cometchat_a11y_poll` (`CometChatPollBubble.kt:251`).
    public static func a11yPollQuestion(_ question: String) -> String {
        String(format: s("cometchat_a11y_poll", "Poll: %1$@"), question)
    }
    /// An option, read aloud: "Option: <text>" — `cometchat_a11y_poll_option_text` (`:353`).
    public static func a11yPollOptionText(_ text: String) -> String {
        String(format: s("cometchat_a11y_poll_option_text", "Option: %1$@"), text)
    }
    /// ", <percent> percent, <votes> votes" — `cometchat_a11y_poll_option_stats` (`:355`). One
    /// plural form, so one vote reads "1 votes" (android-bugs.md L167).
    public static func a11yPollOptionStats(percent: Int, votes: Int) -> String {
        String(format: s("cometchat_a11y_poll_option_stats", ", %1$@ percent, %2$@ votes"), String(percent), String(votes))
    }
    /// ", your vote" — `cometchat_a11y_poll_your_vote` (`:357`).
    public static var a11yPollYourVote: String { s("cometchat_a11y_poll_your_vote", ", your vote") }
}

import Foundation

/// Every text decision the flag-message dialog makes (report/CometChatCore.md §2, §6), so
/// neither toolkit holds a string and both render the same chip text.
///
/// `package`, not public: the three view modules call it; integrators reach the ladder
/// through `localizationMap` (SwiftUI) or `flagReasonLocalizer` (UIKit).
package enum FlagMessageMapper {

    /// The built-in table, keyed by the lower-cased id (CD `:127-133`; KD `:69-73`).
    static func builtIn(_ lowercasedID: String) -> String? {
        switch lowercasedID {
        case "spam": CometChatStrings.flagReasonSpam
        case "sexual": CometChatStrings.flagReasonSexual
        case "harassment": CometChatStrings.flagReasonHarassment
        default: nil
        }
    }

    /// A chip's text — Kotlin's `getLocalizedFlagReasonName` (KD `:355-370`), with the map
    /// Compose merges over the built-ins (CD `:127-137`). The first rule that applies wins:
    ///
    /// 1. an empty id → `""`, never the name (K-9);
    /// 2. `localizationMap[id.lowercased()]` — the map's keys are matched as given, so a map
    ///    keyed `"Spam"` never matches (Android's lookup);
    /// 3. the built-in text for `spam` / `sexual` / `harassment`;
    /// 4. the server's name — `""` when it sent none; **never the id** (B-6).
    package static func reasonText(_ reason: FlagReasonItem,
                                   localizationMap: [String: String] = [:]) -> String {
        reasonText(reason, localize: { localizationMap[$0] })
    }

    /// The same ladder with rule 2 as a lookup — the UIKit toolkit's `flagReasonLocalizer`
    /// (v5 `CometChatFlagMessage.swift:61`), which wins when it returns a non-empty string.
    package static func reasonText(_ reason: FlagReasonItem,
                                   localize: (String) -> String?) -> String {
        if reason.id.isEmpty { return "" }
        let id = reason.id.lowercased()
        if let custom = localize(id), !custom.isEmpty { return custom }
        if let builtIn = builtIn(id) { return builtIn }
        return reason.name
    }

    /// The title — "Report" unless overridden; an empty override is a value (state 10).
    package static func title(_ override: String?) -> String {
        override ?? CometChatStrings.reportTitle
    }

    /// The description under the title.
    package static func description(_ override: String?) -> String {
        override ?? CometChatStrings.reportDescription
    }

    /// v5's one label over Android's two keys: "Reason (Optional)" (V5 `:463`; CD `:249-255`).
    package static var remarkLabel: String {
        CometChatStrings.reportReasonLabel + " " + CometChatStrings.reportOptionalLabel
    }

    /// The remark field's placeholder.
    package static func remarkHint(_ override: String?) -> String {
        override ?? CometChatStrings.reportRemarkHint
    }

    /// Cancel's label.
    package static func cancelButtonText(_ override: String?) -> String {
        override ?? CometChatStrings.cancel
    }

    /// Report's label — the title's key, as Android reuses `cometchat_report` (CD `:334`).
    package static func reportButtonText(_ override: String?) -> String {
        override ?? CometChatStrings.reportTitle
    }

    /// The error line — Android's `cometchat_report_error_message`, never v5's
    /// `SOMETHING_WENT_WRONG_ERROR` (V5 `:340`).
    package static var errorText: String { CometChatStrings.reportErrorMessage }
}

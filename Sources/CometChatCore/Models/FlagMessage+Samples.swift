import Foundation

// Fixtures for the flag-message dialog (report/CometChatCore.md §4). Semantic values only: a
// reason carries `id: "spam", name: "Spam"` and the mapper produces "Spam / Unwanted Content",
// so the fixtures exercise the text ladder rather than bake its answer in.
//
// APPEND ONLY — parallel branches append to the sample lists (traps.md).

extension FlagReasonItem {

    /// The fixtures' timestamp — not rendered, but reproducible.
    public static let sampleEpoch = Date(timeIntervalSince1970: 1_760_000_000)

    /// `spam` — a built-in id: the chip says "Spam / Unwanted Content".
    public static let sampleSpam = FlagReasonItem(id: "spam", name: "Spam",
                                                  createdAt: sampleEpoch, updatedAt: sampleEpoch)
    /// `sexual` — a built-in id: "Sexual Content".
    public static let sampleSexual = FlagReasonItem(id: "sexual", name: "Sexual",
                                                    createdAt: sampleEpoch, updatedAt: sampleEpoch)
    /// `harassment` — a built-in id: "Harassment / Bullying".
    public static let sampleHarassment = FlagReasonItem(id: "harassment", name: "Harassment",
                                                        createdAt: sampleEpoch, updatedAt: sampleEpoch)
    /// A server-only reason: the chip says its name.
    public static let sampleImpersonation = FlagReasonItem(id: "impersonation", name: "Impersonation",
                                                           createdAt: sampleEpoch, updatedAt: sampleEpoch)
    /// A reason with no name: the chip says "" — never the id (android-bugs.md B-6).
    public static let sampleUnnamed = FlagReasonItem(id: "other", name: "",
                                                     createdAt: sampleEpoch, updatedAt: sampleEpoch)
    /// A reason with no id: the chip says "" whatever the name (android-bugs.md K-9).
    public static let sampleIdless = FlagReasonItem(id: "", name: "Hidden",
                                                    createdAt: sampleEpoch, updatedAt: sampleEpoch)
    /// A reason whose name is longer than the dialog is wide — clamped to the width.
    public static let sampleLong = FlagReasonItem(
        id: "misleading",
        name: "Misleading or deceptive content that impersonates an official source",
        createdAt: sampleEpoch, updatedAt: sampleEpoch)

    /// The sandbox app's three reasons and one of the app's own.
    public static let samples: [FlagReasonItem] = [sampleSpam, sampleSexual, sampleHarassment,
                                                   sampleImpersonation]

    /// Eight reasons — past the chip list's 210 pt cap, so it scrolls.
    public static let sampleMany: [FlagReasonItem] = samples + [
        FlagReasonItem(id: "violence", name: "Violence", createdAt: sampleEpoch, updatedAt: sampleEpoch),
        FlagReasonItem(id: "hate", name: "Hate Speech", createdAt: sampleEpoch, updatedAt: sampleEpoch),
        FlagReasonItem(id: "scam", name: "Scam or Fraud", createdAt: sampleEpoch, updatedAt: sampleEpoch),
        FlagReasonItem(id: "self_harm", name: "Self Harm", createdAt: sampleEpoch, updatedAt: sampleEpoch),
    ]

    /// The three built-ins beside an unnamed and an id-less reason — two empty chips.
    public static let sampleUnnamedAndIdless: [FlagReasonItem] = [sampleSpam, sampleSexual,
                                                                  sampleHarassment, sampleUnnamed,
                                                                  sampleIdless]
}

extension CometChatError {
    /// A failed `getFlagReasons` — the reasons render as none (android-bugs.md B-1).
    public static let sampleFlagReasonsFailed = CometChatError(code: "ERR_FLAG_REASONS",
                                                               message: "Could not fetch flag reasons")
    /// A failed `flagMessage` — the dialog shows its error line.
    public static let sampleFlagFailed = CometChatError(code: "ERR_FLAG_MESSAGE",
                                                        message: "Could not flag the message")
}

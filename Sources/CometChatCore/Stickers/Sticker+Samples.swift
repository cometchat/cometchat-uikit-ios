import Foundation

// Sample VALUES for the sticker keyboard's stories (stickerkeyboard.md §7), below
// the pure layer for the reason Conversation+Samples gives.
//
// Semantic values only: names, set names and URLs as the extension returns them.
// The `poc://sticker/…` URLs name a sticker; the story's image loader decides what
// each one draws. One set holds a GIF, so `isGif` is exercised; S7's set holds a
// sticker with no URL (`stickerUrl` absent, parsed to `""`), which fails to load at
// once with no image loader involved — so the failed-load state renders in every
// snapshot as well as in the gallery.
//
//   S1 loading · S8 custom views             →  no sets; the state is the fixture
//   S5 error                                  →  StickerKeyboardUIState.sampleFetchFailed
//   S2 one set                                →  StickerSet.sampleSingle
//   S3 many sets, the second selected         →  StickerSet.samples, index 1
//   S4 empty                                  →  no sets
//   S6 extension not enabled                  →  CometChatError.sampleStickersNotEnabled
//   S7 a sticker that failed to load          →  StickerSet.sampleWithFailedSticker

extension Sticker {
    static func sample(_ set: String, _ name: String, ext: String = "png") -> Sticker {
        Sticker(name: name, url: "poc://sticker/\(set.lowercased())/\(name).\(ext)", setName: set)
    }
}

extension StickerSet {

    /// S2 — a single set of eight stickers: two rows of four.
    public static let sampleSingle: [StickerSet] = [
        StickerSet(name: "Emotions", stickers: [
            "happy", "sad", "angry", "surprised", "laughing", "crying", "love", "sleepy",
        ].map { Sticker.sample("Emotions", $0) }),
    ]

    /// S3 — four sets in first-appearance order. The second, `Animals`, is long
    /// enough to scroll, and its stickers are GIFs.
    public static let samples: [StickerSet] = [
        sampleSingle[0],
        StickerSet(name: "Animals", stickers: [
            "cat", "dog", "fox", "owl", "panda", "koala", "tiger", "whale",
            "otter", "sloth", "llama", "frog", "bee", "crab", "duck", "seal",
        ].map { Sticker.sample("Animals", $0, ext: "gif") }),
        StickerSet(name: "Food", stickers: [
            "pizza", "taco", "sushi", "donut", "coffee",
        ].map { Sticker.sample("Food", $0) }),
        StickerSet(name: "Greetings", stickers: [
            "hello", "thanks", "bye",
        ].map { Sticker.sample("Greetings", $0) }),
    ]

    /// S7 — a set whose second sticker has no URL, as the parser produces for a
    /// sticker with no `stickerUrl`.
    public static let sampleWithFailedSticker: [StickerSet] = [
        StickerSet(name: "Emotions", stickers: [
            Sticker.sample("Emotions", "happy"),
            Sticker(name: "missing", url: "", setName: "Emotions"),
            Sticker.sample("Emotions", "sad"),
            Sticker.sample("Emotions", "love"),
        ]),
    ]
}

extension StickerKeyboardUIState {
    /// S5 — a fetch that failed in the SDK. On the state it seeds, like the other samples,
    /// not on the Kit's error type.
    public static let sampleFetchFailed = StickerKeyboardUIState.error(CometChatError(
        code: "ERR_NETWORK", message: "The network request failed."))
}

extension CometChatError {
    /// S6 — the stickers extension is off. The error the Kit itself reports.
    public static let sampleStickersNotEnabled = SDKStickerDataSource.extensionNotEnabled
}

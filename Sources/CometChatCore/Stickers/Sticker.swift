import Foundation

/// One sticker — Android's `Sticker` (`chatuikit-core/…/domain/model/Sticker.kt:29-43`).
///
/// The three fields are the only ones the Kit reads from the stickers extension's
/// response (`stickerName`, `stickerUrl`, `stickerSetName`); the response's
/// `stickerOrder`, `stickerSetId`, `stickerSetOrder` and `id` are not carried, as on
/// Android. The URL stays a `String`, as Android's does: a sticker with no
/// `stickerUrl` has `""`, which is not a `URL`.
///
/// Not `Identifiable`: Android's `Sticker` has no identity beyond its values, and
/// two stickers with the same values are the same sticker.
public struct Sticker: Hashable, Sendable {
    /// The sticker's name — `stickerName`, or `""` when the response has none.
    public let name: String
    /// The image's URL — `stickerUrl`, or `""`. A static image or a GIF.
    public let url: String
    /// The name of the set it belongs to — `stickerSetName`, or `""`.
    public let setName: String

    /// Creates a sticker from its three fields.
    public init(name: String, url: String, setName: String) {
        self.name = name
        self.url = url
        self.setName = setName
    }

    /// Whether the URL ends in `.gif`, ignoring case (`Sticker.kt:42`).
    public var isGif: Bool { url.lowercased().hasSuffix(".gif") }
}

/// A named group of stickers — Android's `StickerSet`
/// (`chatuikit-core/…/domain/model/StickerSet.kt:26-52`). Its tab icon is its first
/// sticker's URL.
///
/// Identified by ``name``: the fetch groups stickers by set name, so no two sets it
/// produces share one.
public struct StickerSet: Identifiable, Hashable, Sendable {
    /// The set's name — the `stickerSetName` its stickers share.
    public let name: String
    /// The set's stickers, in the order the response listed them.
    public let stickers: [Sticker]
    /// The tab icon's URL. ``init(name:stickers:)`` derives it from the first sticker.
    public let iconURL: String

    /// The set's ``name``.
    public var id: String { name }

    /// Android's primary constructor — every field given.
    public init(name: String, stickers: [Sticker], iconURL: String) {
        self.name = name
        self.stickers = stickers
        self.iconURL = iconURL
    }

    /// Android's `StickerSet.fromMapEntry` (`StickerSet.kt:44-50`): the icon is the
    /// first sticker's URL, or `""` for an empty set.
    public init(name: String, stickers: [Sticker]) {
        self.init(name: name, stickers: stickers, iconURL: stickers.first?.url ?? "")
    }
}

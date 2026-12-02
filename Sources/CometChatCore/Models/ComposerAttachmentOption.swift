import Foundation

/// An option in the composer's attachment menu — Android's `CometChatMessageComposerAction`
/// (`chatuikit-core/…/core/domain/model/CometChatMessageComposerAction.kt:24-59`), its
/// fields and its eight built-in ids.
///
/// Custom options are appended after the built-ins (VM:781). Compose reads only ``id``,
/// ``title`` and ``icon``, and routes a custom option's tap to `onAttachmentOptionClick`,
/// never to ``onClick`` (plan D5).
///
/// Android's resource and colour integers become Core-safe values: ``icon`` is an image
/// name the toolkit resolves; colours are ARGB; `nil` stands for Android's `0` ("unset") and,
/// for ``cornerRadius``, its `-1`. ``titleAppearance`` is Android's style resource, which
/// has no iOS counterpart; it is carried for parity and no toolkit reads it.
public struct ComposerAttachmentOption: Identifiable, Equatable, Sendable {
    /// One of the built-in ids for a built-in option, or the app's own for a custom one.
    public var id: String
    /// The label shown in the menu.
    public var title: String
    /// A font name.
    public var titleFont: String?
    /// ARGB.
    public var titleColor: UInt32?
    /// Android's `@StyleRes`; not read on iOS.
    public var titleAppearance: Int?
    /// An image name.
    public var icon: String?
    /// ARGB.
    public var iconTintColor: UInt32?
    /// ARGB.
    public var iconBackground: UInt32?
    /// ARGB.
    public var background: UInt32?
    /// Corner radius; `nil` is Android's `-1`, unset.
    public var cornerRadius: Int?
    /// Android's `OnClick`.
    public var onClick: (@MainActor @Sendable () -> Void)?

    /// An option; every field but `id` and `title` is unset by default.
    public init(id: String = "", title: String = "", titleFont: String? = nil, titleColor: UInt32? = nil,
                titleAppearance: Int? = nil, icon: String? = nil, iconTintColor: UInt32? = nil,
                iconBackground: UInt32? = nil, background: UInt32? = nil, cornerRadius: Int? = nil,
                onClick: (@MainActor @Sendable () -> Void)? = nil) {
        self.id = id
        self.title = title
        self.titleFont = titleFont
        self.titleColor = titleColor
        self.titleAppearance = titleAppearance
        self.icon = icon
        self.iconTintColor = iconTintColor
        self.iconBackground = iconBackground
        self.background = background
        self.cornerRadius = cornerRadius
        self.onClick = onClick
    }

    /// Every field, and whether ``onClick`` is set — a closure cannot be compared. Android
    /// compares it by reference, so two options built with separate lambdas differ there and
    /// are equal here.
    public static func == (lhs: ComposerAttachmentOption, rhs: ComposerAttachmentOption) -> Bool {
        lhs.id == rhs.id && lhs.title == rhs.title && lhs.titleFont == rhs.titleFont &&
            lhs.titleColor == rhs.titleColor && lhs.titleAppearance == rhs.titleAppearance &&
            lhs.icon == rhs.icon && lhs.iconTintColor == rhs.iconTintColor &&
            lhs.iconBackground == rhs.iconBackground && lhs.background == rhs.background &&
            lhs.cornerRadius == rhs.cornerRadius && (lhs.onClick == nil) == (rhs.onClick == nil)
    }

    // MARK: - Built-in ids (Android's `ID_…`, matching `UIKitConstants.ComposerAction`)

    /// Take a photo with the camera.
    public static let idCamera = "camera"
    /// Pick an image.
    public static let idImage = "image"
    /// Pick a video.
    public static let idVideo = "video"
    /// Pick an audio file.
    public static let idAudio = "audio"
    /// Pick a document.
    public static let idDocument = "document"
    /// Create a poll.
    public static let idPoll = "extension_poll"
    /// Create a collaborative document.
    public static let idCollaborativeDocument = "extension_document"
    /// Create a collaborative whiteboard.
    public static let idCollaborativeWhiteboard = "extension_whiteboard"

    /// The eight built-in ids, in the order the view model builds its default options
    /// (VM:681-800).
    public static let builtInIds: [String] = [
        idCamera, idImage, idVideo, idAudio, idDocument,
        idPoll, idCollaborativeDocument, idCollaborativeWhiteboard,
    ]
}

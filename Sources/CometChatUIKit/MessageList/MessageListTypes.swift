import UIKit
import CometChatSDK
import CometChatCore

// The UIKit message list's small public types — v5's names (`UIKitConstants.swift:119-142`,
// `CometChatMessageOption.swift` at origin/master-v5), made Objective-C visible (CometChatUIKit.md §6).

/// Which side a bubble sits on — v5's `MessageBubbleAlignment` (`UIKitConstants.swift:119-123`),
/// the second argument of every ``CometChatMessageTemplate`` closure.
@objc public enum MessageBubbleAlignment: Int, Sendable {
    case left
    case right
    case center

    /// Core's semantic alignment as v5's side.
    public init(_ alignment: MessageAlignment) {
        switch alignment {
        case .incoming: self = .left
        case .outgoing: self = .right
        case .centred: self = .center
        }
    }

    /// Back to Core's semantic alignment.
    public var messageAlignment: MessageAlignment {
        switch self {
        case .left: .incoming
        case .right: .outgoing
        case .center: .centred
        }
    }
}

/// How the list lays out bubbles — v5's `MessageListAlignment` (`UIKitConstants.swift:137-142`) and
/// the Kotlin toolkit's `UIKitConstants.MessageListAlignment`. `.leftAligned` puts every message on
/// the left, names included (`MessageAdapter.kt:645-660`, `:745-760`); receipts stay on my own
/// messages (bubbles.md §3 "Receipt"). `@objc` so an Objective-C host can set it.
@objc public enum MessageListAlignment: Int, Sendable {
    case standard
    case leftAligned
}

/// The margins one side's bubbles take inside their row — Android's `BubbleMargins`
/// (`MessageAdapter.kt:55-61`), whose `-1` means "keep the default"; `top` / `bottom` / `left` /
/// `right` are Kotlin's `setBubbleMargin(top:bottom:left:right:)` argument order (KML `:3495`),
/// `left` / `right` being Android's `start` / `end`. v5 has no equivalent, so the name is Android's.
///
/// The values **add** to the row's own p1 / p4 padding, as Android's margins add to the row parent's
/// padding (`MessageAdapter.kt:1301-1307`, `:1374-1381`).
@objc(CometChatBubbleMargins)
@MainActor
public final class BubbleMargins: NSObject {
    @objc public var top: CGFloat = -1
    @objc public var bottom: CGFloat = -1
    @objc public var left: CGFloat = -1
    @objc public var right: CGFloat = -1

    @objc public override init() { super.init() }

    @objc public init(top: CGFloat, bottom: CGFloat, left: CGFloat, right: CGFloat) {
        self.top = top
        self.bottom = bottom
        self.left = left
        self.right = right
        super.init()
    }
}

/// One entry of the long-press menu, in UIKit's currency — v5's `CometChatMessageOption`
/// (`CometChatMessageOption.swift:23-46`), a class so Objective-C can build one. The built-in
/// options arrive as these too, built from Core's `MessageOption` with their glyphs resolved.
///
/// `onItemClick` is kept for v5 source compatibility and is **never called**: the Kotlin popup builds
/// its rows without the option's own click, so every option goes to the list's handling and then to
/// `onMessageOptionClick` (`CometChatMessageList.kt:4466-4480`; android-bugs.md L210).
@objc(CometChatMessageOption)
public final class CometChatMessageOption: NSObject {
    /// Android's option id (`UIKitConstants.MessageOption`) — `"reply"`, `"copy"`, …, or your own.
    @objc public let id: String
    @objc public let title: String
    @objc public let icon: UIImage?
    /// `nil` takes the menu's colour; the built-in Delete takes the theme's error colour.
    @objc public var titleColor: UIColor?
    @objc public var iconTintColor: UIColor?
    @objc public var backgroundColor: UIColor?
    @objc public var onItemClick: ((_ message: BaseMessage?) -> Void)?

    @objc public init(id: String, title: String, icon: UIImage?,
                      onItemClick: ((_ message: BaseMessage?) -> Void)? = nil) {
        self.id = id
        self.title = title
        self.icon = icon
        self.onItemClick = onItemClick
        super.init()
    }

    /// One of Core's options, its glyph resolved and its colours made `UIColor`s.
    @MainActor
    convenience init(_ option: MessageOption, theme: CometChatUIKitTheme) {
        self.init(id: option.id.rawValue, title: option.title, icon: option.icon.flatMap(Self.image))
        titleColor = option.titleColor.map(CometChatUIKitTheme.uiColor)
        iconTintColor = option.iconTintColor.map(CometChatUIKitTheme.uiColor)
        backgroundColor = option.backgroundColor.map(CometChatUIKitTheme.uiColor)
    }

    static func image(_ icon: MessageOptionIcon) -> UIImage? {
        switch icon {
        case .system(let name): UIImage(systemName: name)
        case .asset(let asset): asset.uiImage
        }
    }

    public override func isEqual(_ object: Any?) -> Bool {
        (object as? CometChatMessageOption)?.id == id
    }

    public override var hash: Int { id.hashValue }
}

/// The UIKit way to observe the message list — v5's six callbacks (surface.md §2 "callbacks"),
/// `@objc optional` so an Objective-C host can conform. The fluent `set(on…:)` closures are the
/// same callbacks; both fire.
@objc(CometChatMessageListDelegate)
@MainActor
public protocol CometChatMessageListDelegate: AnyObject {
    @objc optional func onThreadRepliesClick(message: BaseMessage)
    @objc optional func onReactionClick(reaction: ReactionCount, message: BaseMessage?)
    @objc optional func onReactionListItemClick(reaction: CometChatSDK.Reaction, message: BaseMessage?)
    @objc optional func onError(error: NSError)
    @objc optional func onLoad(messages: [BaseMessage])
    @objc optional func onEmpty()
}

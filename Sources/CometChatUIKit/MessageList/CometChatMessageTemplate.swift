import UIKit
import CometChatSDK
import CometChatCore

/// **The UIKit list's cell factory** — v5's `CometChatMessageTemplate`
/// (`Components/Shared/Models/CometChatMessageTemplate.swift` at origin/master-v5), kept by name and
/// shape so a v5 template keeps working (plan D4; CometChatUIKit.md §4; surface.md §1).
///
/// Its eight closures take v5's `(BaseMessage?, MessageBubbleAlignment, UIViewController?)` — the
/// message as the SDK holds it (the store's `sdkMessage(for:)`), the side, and the controller the
/// list sits in (resolved from the responder chain, in place of v5's `set(controller:)`).
///
/// **Resolution, per slot** (plan §5 rule 4): the template's closure when it returns a view, else
/// the list's built-in view for the kind, else nothing. `bubbleView` replaces the whole row. The key
/// is ``kind`` — Core's `MessageKind`, built from ``category`` and ``type`` — not v5's
/// `"category_type"` string. A deleted message is not a key: its content is the tombstone whatever
/// a template registers (bubbles.md B1, android-bugs.md L14).
///
/// Not a `BubbleFactory`: that protocol is `CometChatUI`'s, which this module does not import
/// (`Package.swift` — `CometChatUIKit` depends on `CometChatCore` and the SDK only).
///
/// **Deviation, recorded:** v5's template is a `struct`. This is an `NSObject` subclass so an
/// Objective-C host can register one (CometChatUIKit.md §6). Swift source that builds and mutates a
/// template compiles unchanged; a copy now shares its closures with the original.
@objc(CometChatMessageTemplate)
@MainActor
public final class CometChatMessageTemplate: NSObject {

    /// A view slot: the message, the side, the host controller.
    public typealias ViewSlot = (_ message: BaseMessage?, _ alignment: MessageBubbleAlignment,
                                 _ controller: UIViewController?) -> UIView?
    /// The kind's menu — v5's `options` closure. A non-`nil` answer replaces the default options.
    public typealias OptionsSlot = (_ message: BaseMessage?, _ group: Group?,
                                    _ controller: UIViewController?) -> [CometChatMessageOption]?

    /// The SDK category — `message`, `custom`, `action`, `call`, `interactive`, `agentic`, `card`.
    @objc public var category: String
    /// The SDK type or extension type — `text`, `image`, `extension_poll`, or your own.
    @objc public var type: String
    @objc public var contentView: ViewSlot?
    /// The whole row: header, bubble, footer and all — v5's `set(bubbleView:)`.
    @objc public var bubbleView: ViewSlot?
    @objc public var headerView: ViewSlot?
    @objc public var footerView: ViewSlot?
    @objc public var bottomView: ViewSlot?
    @objc public var options: OptionsSlot?
    @objc public var statusInfoView: ViewSlot?
    @objc public var replyView: ViewSlot?
    /// The leading column — Android's `leading_view` container, the avatar's
    /// (`setLeadingViewProvider`, KML `:3605-3608`). A view here **replaces** the avatar, as Kotlin's
    /// `handleView` empties the container before adding (`CometChatMessageBubble.kt:1151-1171`,
    /// `:1193-1196`); `hideAvatar` and a centred row still hide the whole column (`:645-653`).
    ///
    /// v5's template has no leading slot; this is the eight-slot set the Kotlin toolkit exposes, so
    /// the name is Android's. Not an initialiser parameter — v5's `init` keeps its ten labels, and so
    /// does its Objective-C selector.
    @objc public var leadingView: ViewSlot?
    /// The thread indicator's row under the bubble — Android's `view_replies` container
    /// (`setThreadViewProvider`, KML `:3688-3691`). A view here replaces the built-in "N replies"
    /// row; a centred row still hides it (`CometChatMessageBubble.kt:722-727`).
    @objc public var threadView: ViewSlot?

    /// v5's initialiser; every closure now defaults to `nil` (source-compatible — surface.md §1).
    /// ``leadingView`` and ``threadView`` are properties only: adding them here would rename the
    /// Objective-C selector (CometChatUIKit.md §6).
    @objc public init(category: String, type: String,
                      contentView: ViewSlot? = nil, bubbleView: ViewSlot? = nil,
                      headerView: ViewSlot? = nil, footerView: ViewSlot? = nil,
                      bottomView: ViewSlot? = nil, options: OptionsSlot? = nil,
                      statusInfoView: ViewSlot? = nil, replyView: ViewSlot? = nil) {
        self.category = category
        self.type = type
        self.contentView = contentView
        self.bubbleView = bubbleView
        self.headerView = headerView
        self.footerView = footerView
        self.bottomView = bottomView
        self.options = options
        self.statusInfoView = statusInfoView
        self.replyView = replyView
        super.init()
    }

    /// The template's key.
    public var kind: MessageKind { MessageKind(category: category, type: type) }

    /// A kind's lookup key: the SDK's `message` / `audio` for a voice note, which only this Kit's
    /// mapper splits out (`MessageKind.voiceNote`, bubbles.md B7) — a v5 `message_audio` template
    /// draws voice notes too, as v5's did.
    static func key(for kind: MessageKind) -> MessageKind {
        kind == .voiceNote ? .audio : kind
    }
}

//
//  CometChatLayoutDirection.swift
//
//  The kit's own layout-direction setting (ENG-41328, decision D-RTL-2).
//
//  Resolution order for a kit view:
//    media LTR -> its own setting -> nearest enclosing kit component -> global -> host.
//  "Host" means nothing is applied, so the view follows the app exactly as before.
//
//  UIKit does not pass `semanticContentAttribute` from a view to its subviews, so the
//  resolved direction is pushed down the view tree by `kitApplyLayoutDirection()`.
//

import UIKit

// MARK: - Global setting

/// Process-wide kit direction. A component reads it once, when it is created.
enum CometChatLayoutDirectionStore {
    private static let lock = NSLock()
    private static var direction: UIUserInterfaceLayoutDirection?
    private static var configured = false

    static var global: UIUserInterfaceLayoutDirection? {
        get {
            lock.lock()
            defer { lock.unlock() }
            return direction
        }
        set {
            lock.lock()
            defer { lock.unlock() }
            direction = newValue
            if newValue != nil { configured = true }
        }
    }

    /// How many runtime `CometChatUIKit.set(layoutDirection:)` calls have been made. Guarded by `lock`.
    /// `CometChatUIKit(uiKitSettings:)` reads it when called, so its asynchronous completion can tell
    /// whether the integrator set a direction in the meantime (see `apply(_:unlessRuntimeSetSince:)`).
    private static var runtimeSets = 0

    static var runtimeSetCount: Int {
        lock.lock()
        defer { lock.unlock() }
        return runtimeSets
    }

    /// The runtime setter: writes the global and counts the call, nil included.
    static func setAtRuntime(_ newValue: UIUserInterfaceLayoutDirection?) {
        lock.lock()
        defer { lock.unlock() }
        runtimeSets += 1
        direction = newValue
        if newValue != nil { configured = true }
    }

    /// Writes the global only if no runtime set has happened since `start` was read from
    /// `runtimeSetCount`. The check and the write share one lock, so a runtime set from another
    /// thread cannot land between them and be overwritten. Prevents the init completion from
    /// resetting a direction the integrator set right after calling init.
    static func apply(_ newValue: UIUserInterfaceLayoutDirection?, unlessRuntimeSetSince start: Int) {
        lock.lock()
        defer { lock.unlock() }
        guard runtimeSets == start else { return }
        direction = newValue
        if newValue != nil { configured = true }
    }

    /// False until a global or a per-component direction has been set in this process.
    /// While false, nothing can resolve to a direction, so the default path (nothing set)
    /// skips the responder-chain walk on every layout pass.
    static var isInUse: Bool {
        lock.lock()
        defer { lock.unlock() }
        return configured
    }

    static func markInUse() {
        lock.lock()
        configured = true
        lock.unlock()
    }

    /// The direction of the component that is opening an overlay right now. Main thread only.
    /// Lets an action closure supplied through a slot (for example the polls attachment
    /// option), which has no reference to the component, open its screen in that direction.
    /// `nil` means no component is opening anything.
    private(set) static var overlay: CometChatOverlayDirection?

    /// Runs `body` with `direction` as the overlay direction, then restores the previous one.
    static func withOverlay(_ direction: CometChatOverlayDirection, _ body: () -> Void) {
        let previous = overlay
        overlay = direction
        defer { overlay = previous }
        body()
    }

    static func attribute(for direction: UIUserInterfaceLayoutDirection) -> UISemanticContentAttribute {
        direction == .rightToLeft ? .forceRightToLeft : .forceLeftToRight
    }

    /// Pushes `attribute` into `view` and every subview, except nested kit components that
    /// resolve their own direction (an explicit setting, or a player).
    static func push(_ attribute: UISemanticContentAttribute, into view: UIView) {
        // Message text follows its own language (ENG-41306): its label is neither aligned nor
        // given a direction, so it stays `.natural` / `.unspecified` under every setting.
        if view is CometChatMessageTextContent { return }
        let changed = view.semanticContentAttribute != attribute
        if changed {
            view.semanticContentAttribute = attribute
        }
        for subview in view.subviews {
            if let host = subview as? CometChatLayoutDirectionHost,
               host.kitDirection.explicit != nil || host.kitDirection.isMedia {
                continue
            }
            // A player control keeps the direction it was given (ENG-41498).
            if subview.kitIsPlayerControl { continue }
            push(attribute, into: subview)
        }
        if changed {
            redrawFlaggedImage(in: view)
        }
    }

    /// An image view draws a flagged image (`imageFlippedForRightToLeftLayoutDirection()`) for the
    /// direction it had when it was laid out, and does not redraw when its `semanticContentAttribute`
    /// changes later. So a directional icon already laid out when the kit pushes its direction (for
    /// example `set(layoutDirection:)` on a shown component) kept its old mirroring. Setting the
    /// image again makes the view draw it for the new direction. A button lays out its own image
    /// view when its direction changes and that undoes the redraw, so a button is laid out first.
    private static func redrawFlaggedImage(in view: UIView) {
        let imageView: UIImageView
        if let button = view as? UIButton {
            // Read the image the button was given before touching `imageView`: asking a button for its
            // image view creates one, and a button with no image must not gain an empty subview.
            guard let buttonImage = button.currentImage ?? button.configuration?.image,
                  buttonImage.flipsForRightToLeftLayoutDirection,
                  let buttonImageView = button.imageView else { return }
            button.layoutIfNeeded()
            imageView = buttonImageView
        } else if let plain = view as? UIImageView, !(plain.superview is UIButton) {
            imageView = plain
        } else {
            return
        }
        guard let image = imageView.image, image.flipsForRightToLeftLayoutDirection else { return }
        imageView.image = nil
        imageView.image = image
    }

    /// Makes `view` a player control: it and its subviews go left-to-right now, and a later
    /// `push` from an enclosing component skips it instead of overwriting that. Player rows
    /// are LTR under every setting (ENG-41307); without the skip, a push that arrives after
    /// the row was set (the composer re-pushing before the recorder lays out again) turned
    /// the delete / record / stop row and a video tile's play overlay right-to-left.
    static func keepLeftToRight(_ view: UIView) {
        keep(view, in: .leftToRight)
    }

    /// Like `keepLeftToRight(_:)` for any direction: `view` and its subviews take `direction` now,
    /// and a later `push` from an enclosing component skips it. For content that follows its own
    /// language (the columns of a markdown table in an AI reply, ENG-57126).
    static func keep(_ view: UIView, in direction: UIUserInterfaceLayoutDirection) {
        view.kitIsPlayerControl = true
        push(attribute(for: direction), into: view)
    }

    /// Gives the search field of `searchBar` the direction the app has set, so it mirrors with
    /// the rest of the screen. Only for the kit's follow-the-app mode: with an explicit direction
    /// `push` sets it. `fallback` is the screen's own attribute, for a bar that is not in a window
    /// yet and so has not taken the app's appearance value.
    static func matchSearchField(of searchBar: UISearchBar, fallback: UISemanticContentAttribute) {
        let attribute = searchBar.semanticContentAttribute == .unspecified ? fallback : searchBar.semanticContentAttribute
        let field = searchBar.searchTextField
        if attribute != .unspecified, field.semanticContentAttribute != attribute {
            field.semanticContentAttribute = attribute
        }
    }

    /// Pushes `attribute` into the views a controller hands to its navigation item: the search
    /// bar, the title view and the custom view of every bar button item. They sit in the
    /// navigation bar, outside the controller's view tree, so without this the rows mirror
    /// while the search bar and the selection close button stay LTR.
    static func push(_ attribute: UISemanticContentAttribute, intoNavigationItemOf controller: UIViewController) {
        let item = controller.navigationItem
        if let searchBar = item.searchController?.searchBar {
            push(attribute, into: searchBar)
        }
        if let titleView = item.titleView {
            push(attribute, into: titleView)
        }
        for barItem in (item.leftBarButtonItems ?? []) + (item.rightBarButtonItems ?? []) {
            if let customView = barItem.customView {
                push(attribute, into: customView)
            }
        }
    }

    /// The direction of the first strong (alphabetic) character of `text`, or nil when it has
    /// none (digits, emoji, punctuation). Covers the right-to-left scripts: Hebrew, Arabic,
    /// Syriac, Thaana, N'Ko, their presentation forms and the historic RTL blocks.
    static func contentDirection(of text: String?) -> UIUserInterfaceLayoutDirection? {
        guard let text else { return nil }
        for scalar in text.unicodeScalars where scalar.properties.isAlphabetic {
            switch scalar.value {
            case 0x0590...0x08FF, 0xFB1D...0xFDFF, 0xFE70...0xFEFF, 0x10800...0x10FFF, 0x1E800...0x1EFFF:
                return .rightToLeft
            default:
                return .leftToRight
            }
        }
        return nil
    }

    /// Presents `controller` from `presenter` in `overlay`'s direction. For kit code that has
    /// no component reference to call `kitPresent` on, but did get the opener's direction.
    /// `overlay == nil` means no component is opening it: nothing is applied.
    static func present(_ controller: UIViewController,
                        from presenter: UIViewController?,
                        overlay: CometChatOverlayDirection?,
                        animated: Bool,
                        completion: (() -> Void)? = nil) {
        guard let presenter else { return }
        inherit(overlay, into: controller)
        presenter.present(controller, animated: animated) {
            // Views the system builds while presenting (alert content) exist only now.
            inherit(overlay, into: controller)
            completion?()
        }
    }

    /// Makes a controller the kit opens take `direction`. Kit screens that take part in
    /// resolution get it as their own setting; any other controller (system alerts,
    /// navigation wrappers) gets it pushed into its view.
    static func inherit(_ overlay: CometChatOverlayDirection?, into controller: UIViewController) {
        guard let overlay else { return }
        if let host = controller as? CometChatLayoutDirectionHost {
            host.kitAdopt(overlay)
            return
        }
        // An opener that follows the app has nothing to hand on: a system controller does too.
        if let direction = overlay.direction {
            push(attribute(for: direction), into: controller.view)
        }
        if let navigation = controller as? UINavigationController {
            navigation.viewControllers.forEach { inherit(overlay, into: $0) }
        }
    }
}

/// The direction a kit overlay (screen, alert, sheet, toast) takes from the component that
/// opens it. `direction == nil` means that component follows the app, and the overlay must
/// too: without this, an overlay created after `CometChatUIKit.set(layoutDirection:)` would
/// pick up the new global while the component that opened it keeps following the app.
struct CometChatOverlayDirection {
    let direction: UIUserInterfaceLayoutDirection?
}

extension CometChatUIKit {

    /// Sets the kit-wide layout direction. `nil` goes back to following the app.
    ///
    /// Applies to components created afterwards; components that already exist keep
    /// the direction they were created with (no live re-layout). A later
    /// `CometChatUIKit(uiKitSettings:)` replaces this value with the one in its settings, and
    /// goes back to following the app when those settings have no direction.
    ///
    /// Order: init applies its settings when it completes, which is after it returns. A direction
    /// set here after `CometChatUIKit(uiKitSettings:)` was called wins over the settings, whether
    /// it is set before or after that completion runs. One set before init is called is replaced.
    public static func set(layoutDirection: UIUserInterfaceLayoutDirection?) {
        CometChatLayoutDirectionStore.setAtRuntime(layoutDirection)
    }

    /// Makes the direction in `settings` the kit-wide one. Initialising again with settings that
    /// have no direction goes back to following the app.
    static func applyLayoutDirection(from settings: UIKitSettings) {
        CometChatLayoutDirectionStore.global = settings.layoutDirection
    }

    /// Same, for the `CometChat.init` completion: skipped if `set(layoutDirection:)` was called after
    /// init was called (`start` is the `runtimeSetCount` read at that moment).
    static func applyLayoutDirection(from settings: UIKitSettings, unlessRuntimeSetSince start: Int) {
        CometChatLayoutDirectionStore.apply(settings.layoutDirection, unlessRuntimeSetSince: start)
    }
}

// MARK: - Message text

/// A label that shows message text (text, link preview and translation bubbles, quote blocks).
/// ENG-41306: message text follows its own language. The label keeps `.natural` alignment and a
/// `.natural` base writing direction, and the push-down skips it, so the kit never forces a
/// `semanticContentAttribute` on it: an English message in an RTL chat reads left to right and
/// an Arabic one in an LTR chat reads right to left, while the bubble stays on the sender's side.
protocol CometChatMessageTextContent: UILabel {}

extension NSAttributedString {

    /// Gives every paragraph the alignment and base writing direction of its own first strong
    /// letter (ENG-41306): Arabic is right-aligned and reads right to left even in an LTR chat,
    /// English is left-aligned and reads left to right even in an RTL chat. The values are
    /// explicit because TextKit resolves `.natural` from the process direction, not from the
    /// text. A paragraph without a strong letter (digits, emoji) and an alignment the bubble
    /// chose itself (a centred emoji) are left as they are.
    func kitParagraphsFollowingTheirOwnLanguage() -> NSAttributedString {
        let result = NSMutableAttributedString(attributedString: self)
        let text = result.string as NSString
        text.enumerateSubstrings(in: NSRange(location: 0, length: text.length), options: .byParagraphs) { paragraph, _, enclosing, _ in
            guard enclosing.length > 0,
                  let direction = CometChatLayoutDirectionStore.contentDirection(of: paragraph) else { return }
            let current = result.attribute(.paragraphStyle, at: enclosing.location, effectiveRange: nil) as? NSParagraphStyle
            let style = (current?.mutableCopy() as? NSMutableParagraphStyle) ?? NSMutableParagraphStyle()
            if style.alignment == .natural {
                style.alignment = direction == .rightToLeft ? .right : .left
            }
            style.baseWritingDirection = direction == .rightToLeft ? .rightToLeft : .leftToRight
            result.addAttribute(.paragraphStyle, value: style, range: enclosing)
        }
        return result
    }
}

extension HyperlinkLabel: CometChatMessageTextContent {}
extension CopyableBlockquoteLabel: CometChatMessageTextContent {}

// MARK: - Per-view state

/// What a kit view remembers about its own direction.
final class CometChatLayoutDirectionState {
    /// Set by `set(layoutDirection:)`. `nil` means inherit.
    var explicit: UIUserInterfaceLayoutDirection? {
        didSet { if explicit != nil { CometChatLayoutDirectionStore.markInUse() } }
    }
    /// The global value at the moment the component was created. An overlay opened by a
    /// component that follows the app drops it (see `CometChatOverlayDirection`).
    var capturedGlobal: UIUserInterfaceLayoutDirection?
    /// What was last pushed down, so going back to "not set" can undo it.
    var applied: UISemanticContentAttribute?
    /// Audio and video players are LTR under every setting.
    let isMedia: Bool

    init(isMedia: Bool = false) {
        self.capturedGlobal = CometChatLayoutDirectionStore.global
        self.isMedia = isMedia
    }
}

/// A kit view or view controller that takes part in direction resolution.
/// Conformers keep a `let kitDirection = CometChatLayoutDirectionState()` property,
/// so the global is captured when the object is created.
protocol CometChatLayoutDirectionHost: UIResponder {
    var kitDirection: CometChatLayoutDirectionState { get }
    /// The view the direction is pushed into (nil while a controller's view is not loaded).
    var kitRootView: UIView? { get }
}

extension CometChatLayoutDirectionHost where Self: UIView {
    var kitRootView: UIView? { self }
}

extension CometChatLayoutDirectionHost where Self: UIViewController {
    var kitRootView: UIView? { viewIfLoaded }
}

extension CometChatLayoutDirectionHost {

    /// The direction this view resolves to, or nil to follow the host app.
    var kitResolvedDirection: UIUserInterfaceLayoutDirection? {
        if kitDirection.isMedia { return .leftToRight }
        // Nothing has been set anywhere in the process: skip the walk (default path).
        guard CometChatLayoutDirectionStore.isInUse else { return nil }
        if let explicit = kitDirection.explicit { return explicit }
        // The nearest enclosing kit component decides, even when it resolves to "follow the
        // app": a cell or overlay created after `CometChatUIKit.set(layoutDirection:)` must
        // not pick up the new global inside a component that was created before it.
        var responder = next
        while let current = responder {
            if let host = current as? CometChatLayoutDirectionHost {
                return host.kitResolvedDirection
            }
            responder = current.next
        }
        return kitDirection.capturedGlobal
    }

    /// Stores this component's own setting and schedules a new pass.
    /// `nil` (or "auto") means not set: inherit.
    func kitSet(layoutDirection: UIUserInterfaceLayoutDirection?) {
        kitDirection.explicit = layoutDirection
        kitRootView?.setNeedsLayout()
        kitApplyLayoutDirection()
    }

    /// Makes this component open in `source`'s direction. For controllers the kit
    /// presents (popups, sheets), which sit outside the source's view tree.
    func kitInheritLayoutDirection(from source: CometChatLayoutDirectionHost) {
        kitAdopt(source.kitOverlayDirection)
    }

    /// What an overlay opened by this component takes.
    var kitOverlayDirection: CometChatOverlayDirection {
        CometChatOverlayDirection(direction: kitResolvedDirection)
    }

    /// Takes the direction of the component that opened this overlay. When that component
    /// follows the app, so does this one, whatever the global is now.
    func kitAdopt(_ overlay: CometChatOverlayDirection) {
        if let direction = overlay.direction {
            kitSet(layoutDirection: direction)
        } else {
            kitDirection.capturedGlobal = nil
            kitRootView?.setNeedsLayout()
            kitApplyLayoutDirection()
        }
    }

    /// Presents `controller` from `presenter` in this component's direction. Use it at every
    /// site where a kit component opens a screen, alert or sheet, so none is missed.
    func kitPresent(_ controller: UIViewController,
                    from presenter: UIViewController?,
                    animated: Bool,
                    completion: (() -> Void)? = nil) {
        CometChatLayoutDirectionStore.present(controller, from: presenter, overlay: kitOverlayDirection,
                                              animated: animated, completion: completion)
    }

    /// Pushes the resolved direction to the root and every subview the kit created.
    /// Does nothing when the direction is not set and was never applied, so the app's
    /// layout is untouched, with one exception: the search field of the navigation item's
    /// search bar is given the direction the app set (so it overwrites a direction an
    /// integrator set on that field themselves). Going back to "not set" hands the subtree back to the app.
    func kitApplyLayoutDirection() {
        guard let root = kitRootView else { return }
        let attribute: UISemanticContentAttribute
        if let direction = kitResolvedDirection {
            attribute = CometChatLayoutDirectionStore.attribute(for: direction)
            kitDirection.applied = attribute
        } else if kitDirection.applied != nil {
            attribute = .unspecified
            kitDirection.applied = nil
        } else {
            // Following the app: push nothing, but UIKit leaves the search field at
            // `.unspecified` when the app sets its direction through the appearance proxy, so
            // the field and its magnifier follow the iPhone language, not the app's choice.
            if let controller = self as? UIViewController,
               let searchBar = controller.navigationItem.searchController?.searchBar {
                CometChatLayoutDirectionStore.matchSearchField(of: searchBar, fallback: root.semanticContentAttribute)
            }
            return
        }
        CometChatLayoutDirectionStore.push(attribute, into: root)
        if let controller = self as? UIViewController {
            CometChatLayoutDirectionStore.push(attribute, intoNavigationItemOf: controller)
        }
    }
}

extension UIResponder {
    /// The nearest kit component this responder sits in, or nil when it sits in none.
    /// For code with no component reference (a bubble's tap closure) that opens a screen.
    var kitEnclosingHost: CometChatLayoutDirectionHost? {
        var responder: UIResponder? = self
        while let current = responder {
            if let host = current as? CometChatLayoutDirectionHost { return host }
            responder = current.next
        }
        return nil
    }
}

private var kitPlayerControlKey: UInt8 = 0

extension UIView {
    /// True for a player control that `CometChatLayoutDirectionStore.push` must skip.
    /// Set through `CometChatLayoutDirectionStore.keepLeftToRight(_:)`.
    var kitIsPlayerControl: Bool {
        get { (objc_getAssociatedObject(self, &kitPlayerControlKey) as? Bool) ?? false }
        set { objc_setAssociatedObject(self, &kitPlayerControlKey, newValue, .OBJC_ASSOCIATION_RETAIN_NONATOMIC) }
    }

    /// Whether the view lays out right to left. Only correct once the direction has
    /// been pushed down to it.
    var isRtl: Bool {
        effectiveUserInterfaceLayoutDirection == .rightToLeft
    }
}

// MARK: - Components

extension CometChatMessageHeader: CometChatLayoutDirectionHost {
    /// Sets the layout direction of this component only. `nil` inherits.
    @discardableResult
    public func set(layoutDirection: UIUserInterfaceLayoutDirection?) -> Self {
        kitSet(layoutDirection: layoutDirection)
        return self
    }
}

extension CometChatMessageList: CometChatLayoutDirectionHost {
    /// Sets the layout direction of this component only. `nil` inherits.
    @discardableResult
    public func set(layoutDirection: UIUserInterfaceLayoutDirection?) -> Self {
        kitSet(layoutDirection: layoutDirection)
        return self
    }
}

extension CometChatMessageComposer: CometChatLayoutDirectionHost {
    /// Sets the layout direction of this component only. `nil` inherits.
    @discardableResult
    public func set(layoutDirection: UIUserInterfaceLayoutDirection?) -> Self {
        kitSet(layoutDirection: layoutDirection)
        return self
    }
}

extension CometChatCompactMessageComposer: CometChatLayoutDirectionHost {
    /// Sets the layout direction of this component only. `nil` inherits.
    @discardableResult
    public func set(layoutDirection: UIUserInterfaceLayoutDirection?) -> Self {
        kitSet(layoutDirection: layoutDirection)
        return self
    }
}

extension CometChatThreadedMessageHeader: CometChatLayoutDirectionHost {
    /// Sets the layout direction of this component only. `nil` inherits.
    @discardableResult
    public func set(layoutDirection: UIUserInterfaceLayoutDirection?) -> Self {
        kitSet(layoutDirection: layoutDirection)
        return self
    }
}

/// Covers every list screen built on `CometChatListBase` (users, groups, conversations,
/// group members, call logs, saved and pinned messages, notification feed, message info).
extension CometChatListBase: CometChatLayoutDirectionHost {
    /// Sets the layout direction of this screen only. `nil` inherits.
    @discardableResult
    public func set(layoutDirection: UIUserInterfaceLayoutDirection?) -> Self {
        kitSet(layoutDirection: layoutDirection)
        return self
    }
}

// MARK: - Base components, cells, overlays and players (no public setting)

extension CometChatAvatar: CometChatLayoutDirectionHost {}
/// Every other public base view (bubbles, receipt, date, badge, status indicator, shimmer, ...).
/// Spec §4.3: inside a component it takes that component's direction; on its own it follows
/// the global setting. Subclasses (the gallery grid and file/audio bubbles, the shimmer
/// skeletons) inherit the conformance.
extension CometChatAIAssistantBubble: CometChatLayoutDirectionHost {}
extension CometChatAgentBadge: CometChatLayoutDirectionHost {}
extension CometChatAttachmentTray: CometChatLayoutDirectionHost {}
extension CometChatBadge: CometChatLayoutDirectionHost {}
extension CometChatCardBubble: CometChatLayoutDirectionHost {}
extension CometChatCollaborativeBubble: CometChatLayoutDirectionHost {}
extension CometChatDate: CometChatLayoutDirectionHost {}
extension CometChatDeleteBubble: CometChatLayoutDirectionHost {}
extension CometChatErrorState: CometChatLayoutDirectionHost {}
extension CometChatFileBubble: CometChatLayoutDirectionHost {}
extension CometChatGroupActionBubble: CometChatLayoutDirectionHost {}
extension CometChatImageBubble: CometChatLayoutDirectionHost {}
extension CometChatInlineVoiceRecorder: CometChatLayoutDirectionHost {}
extension CometChatLinkPreviewBubble: CometChatLayoutDirectionHost {}
extension CometChatLiveReaction: CometChatLayoutDirectionHost {}
extension CometChatMessageTranslationBubble: CometChatLayoutDirectionHost {}
extension CometChatMultiAttachmentBubble: CometChatLayoutDirectionHost {}
extension CometChatNewMessageIndicator: CometChatLayoutDirectionHost {}
extension CometChatPollsBubble: CometChatLayoutDirectionHost {}
extension CometChatQuickReactions: CometChatLayoutDirectionHost {}
extension CometChatQuickView: CometChatLayoutDirectionHost {}
extension CometChatReactions: CometChatLayoutDirectionHost {}
extension CometChatReceipt: CometChatLayoutDirectionHost {}
extension CometChatRichTextToolbar: CometChatLayoutDirectionHost {}
extension CometChatSchedulerBubble: CometChatLayoutDirectionHost {}
extension CometChatSmartReplies: CometChatLayoutDirectionHost {}
extension CometChatShimmerView: CometChatLayoutDirectionHost {}
extension CometChatStatusIndicator: CometChatLayoutDirectionHost {}
extension CometChatStickerBubble: CometChatLayoutDirectionHost {}
extension CometChatSuggestionView: CometChatLayoutDirectionHost {}
extension CometChatTextBubble: CometChatLayoutDirectionHost {}
extension CometChatTimeSlotSelector: CometChatLayoutDirectionHost {}
/// `CometChatButton` inherits the conformance.
extension VerticalButton: CometChatLayoutDirectionHost {}
extension CometChatVideoBubble: CometChatLayoutDirectionHost {}
extension CometChatListItem: CometChatLayoutDirectionHost {}
extension CometChatMessageBubble: CometChatLayoutDirectionHost {}
extension MessagePopupViewController: CometChatLayoutDirectionHost {}
/// Audio player: LTR under every setting.
extension CometChatAudioBubble: CometChatLayoutDirectionHost {}
/// Video player of the media viewer: LTR under every setting.
extension VideoPlayerView: CometChatLayoutDirectionHost {}
/// Audio file player row of the multi-attachment audio bubble: LTR under every setting.
extension AudioFileRowView: CometChatLayoutDirectionHost {}
/// Waveform and seek of the inline voice recorder's playback: LTR under every setting.
extension AudioWaveformView: CometChatLayoutDirectionHost {}

// MARK: - Other public components

extension CometChatIncomingCall: CometChatLayoutDirectionHost {
    /// Sets the layout direction of this component only. `nil` inherits.
    @discardableResult
    public func set(layoutDirection: UIUserInterfaceLayoutDirection?) -> Self {
        kitSet(layoutDirection: layoutDirection)
        return self
    }
}

extension CometChatOutgoingCall: CometChatLayoutDirectionHost {
    /// Sets the layout direction of this component only. `nil` inherits.
    @discardableResult
    public func set(layoutDirection: UIUserInterfaceLayoutDirection?) -> Self {
        kitSet(layoutDirection: layoutDirection)
        return self
    }
}

extension CometChatOngoingCall: CometChatLayoutDirectionHost {
    /// Sets the layout direction of this component only. `nil` inherits.
    @discardableResult
    public func set(layoutDirection: UIUserInterfaceLayoutDirection?) -> Self {
        kitSet(layoutDirection: layoutDirection)
        return self
    }
}

extension CometChatAIAssistanceChatHistory: CometChatLayoutDirectionHost {
    /// Sets the layout direction of this component only. `nil` inherits.
    @discardableResult
    public func set(layoutDirection: UIUserInterfaceLayoutDirection?) -> Self {
        kitSet(layoutDirection: layoutDirection)
        return self
    }
}

extension CometChatCreatePoll: CometChatLayoutDirectionHost {
    /// Sets the layout direction of this component only. `nil` inherits.
    @discardableResult
    public func set(layoutDirection: UIUserInterfaceLayoutDirection?) -> Self {
        kitSet(layoutDirection: layoutDirection)
        return self
    }
}

extension CometChatScopeChange: CometChatLayoutDirectionHost {
    /// Sets the layout direction of this component only. `nil` inherits.
    @discardableResult
    public func set(layoutDirection: UIUserInterfaceLayoutDirection?) -> Self {
        kitSet(layoutDirection: layoutDirection)
        return self
    }
}

extension CometChatReactionList: CometChatLayoutDirectionHost {
    /// Sets the layout direction of this component only. `nil` inherits.
    @discardableResult
    public func set(layoutDirection: UIUserInterfaceLayoutDirection?) -> Self {
        kitSet(layoutDirection: layoutDirection)
        return self
    }
}

extension CometChatActionSheet: CometChatLayoutDirectionHost {
    /// Sets the layout direction of this component only. `nil` inherits.
    @discardableResult
    public func set(layoutDirection: UIUserInterfaceLayoutDirection?) -> Self {
        kitSet(layoutDirection: layoutDirection)
        return self
    }
}

extension CometChatMessagePreview: CometChatLayoutDirectionHost {
    /// Sets the layout direction of this component only. `nil` inherits.
    @discardableResult
    public func set(layoutDirection: UIUserInterfaceLayoutDirection?) -> Self {
        kitSet(layoutDirection: layoutDirection)
        return self
    }
}

extension CometChatCallButtons: CometChatLayoutDirectionHost {
    /// Sets the layout direction of this component only. `nil` inherits.
    @discardableResult
    public func set(layoutDirection: UIUserInterfaceLayoutDirection?) -> Self {
        kitSet(layoutDirection: layoutDirection)
        return self
    }
}

extension CometChatAIConversationStarter: CometChatLayoutDirectionHost {
    /// Sets the layout direction of this component only. `nil` inherits.
    @discardableResult
    public func set(layoutDirection: UIUserInterfaceLayoutDirection?) -> Self {
        kitSet(layoutDirection: layoutDirection)
        return self
    }
}

extension CometChatAISmartReply: CometChatLayoutDirectionHost {
    /// Sets the layout direction of this component only. `nil` inherits.
    @discardableResult
    public func set(layoutDirection: UIUserInterfaceLayoutDirection?) -> Self {
        kitSet(layoutDirection: layoutDirection)
        return self
    }
}

extension CometChatAIConversationSummary: CometChatLayoutDirectionHost {
    /// Sets the layout direction of this component only. `nil` inherits.
    @discardableResult
    public func set(layoutDirection: UIUserInterfaceLayoutDirection?) -> Self {
        kitSet(layoutDirection: layoutDirection)
        return self
    }
}

extension CometChatSearch: CometChatLayoutDirectionHost {
    /// Sets the layout direction of this component only. `nil` inherits.
    @discardableResult
    public func set(layoutDirection: UIUserInterfaceLayoutDirection?) -> Self {
        kitSet(layoutDirection: layoutDirection)
        return self
    }
}

// MARK: - Screens and views the kit opens outside a host's view tree

extension CometChatMediaViewer: CometChatLayoutDirectionHost {
    /// Sets the layout direction of this component only. `nil` inherits.
    @discardableResult
    public func set(layoutDirection: UIUserInterfaceLayoutDirection?) -> Self {
        kitSet(layoutDirection: layoutDirection)
        return self
    }
}

extension CometChatEmojiKeyboard: CometChatLayoutDirectionHost {
    /// Sets the layout direction of this component only. `nil` inherits.
    @discardableResult
    public func set(layoutDirection: UIUserInterfaceLayoutDirection?) -> Self {
        kitSet(layoutDirection: layoutDirection)
        return self
    }
}

extension CometChatMediaRecorder: CometChatLayoutDirectionHost {
    /// Sets the layout direction of this component only. `nil` inherits.
    @discardableResult
    public func set(layoutDirection: UIUserInterfaceLayoutDirection?) -> Self {
        kitSet(layoutDirection: layoutDirection)
        return self
    }
}

extension CometChatStickerKeyboard: CometChatLayoutDirectionHost {
    /// Sets the layout direction of this component only. `nil` inherits.
    @discardableResult
    public func set(layoutDirection: UIUserInterfaceLayoutDirection?) -> Self {
        kitSet(layoutDirection: layoutDirection)
        return self
    }
}

/// Internal report screen: follows the list that opens it.
extension CometChatFlagMessage: CometChatLayoutDirectionHost {}
/// Toasts take the direction of the component that shows them (`CometChatToast.show` has no
/// per-toast setting).
extension CometChatToast: CometChatLayoutDirectionHost {}
/// Cells that sit in a list and apply the list's direction when they lay out.
extension CometChatStreamBubble: CometChatLayoutDirectionHost {}
extension UnreadSeparatorCell: CometChatLayoutDirectionHost {}
extension CometChatSearchListItemImageVideo: CometChatLayoutDirectionHost {}
extension CometChatSearchListItemAttachments: CometChatLayoutDirectionHost {}
extension FilterCell: CometChatLayoutDirectionHost {}
/// Every other reusable cell: applies the enclosing component's direction when it lays out.
extension AIAssistantChatHistoryCell: CometChatLayoutDirectionHost {}
extension AIConversationStarterCell: CometChatLayoutDirectionHost {}
extension AIRepliesCell: CometChatLayoutDirectionHost {}
extension CometChatActionItem: CometChatLayoutDirectionHost {}
extension CometChatAttachmentTileCell: CometChatLayoutDirectionHost {}
extension CometChatCreatePollHeader: CometChatLayoutDirectionHost {}
extension CometChatCreatePollOptions: CometChatLayoutDirectionHost {}
extension CometChatCreatePollQuestions: CometChatLayoutDirectionHost {}
extension CometChatEmojiHeader: CometChatLayoutDirectionHost {}
extension CometChatEmojiKeyboardItem: CometChatLayoutDirectionHost {}
extension CometChatSmartRepliesItem: CometChatLayoutDirectionHost {}
extension ContextMenuTextCell: CometChatLayoutDirectionHost {}
extension EmptyTableViewCell: CometChatLayoutDirectionHost {}
extension FlagMessageCell: CometChatLayoutDirectionHost {}
extension ListModeCell: CometChatLayoutDirectionHost {}
extension NotificationFeedItemCell: CometChatLayoutDirectionHost {}
extension OptionCell: CometChatLayoutDirectionHost {}
extension ReactionListCollectionCell: CometChatLayoutDirectionHost {}
extension StickerCell: CometChatLayoutDirectionHost {}

/// The edge of its own rect a label draws its text against, in the layout direction the label sits in.
/// ENG-57144: a physical `.left` / `.right` alignment is not mirrored, so a label wider than its text
/// (a stretched date tail, an error box) drew the text on the wrong edge in a right to left layout.
enum KitTextEdge {
    case start
    case end

    /// `rect` narrowed to `textWidth` and placed against this edge, so a kit forced either way inside
    /// an app running the other way still lines up. Draw the text in the returned rect with `.natural`.
    func rect(narrowing rect: CGRect, toTextWidth textWidth: CGFloat, isRightToLeft: Bool) -> CGRect {
        let width = min(rect.width, ceil(textWidth))
        let atRight = (self == .start) == isRightToLeft
        return CGRect(x: atRight ? rect.maxX - width : rect.minX, y: rect.minY, width: width, height: rect.height)
    }
}

/// A label that draws its text against the start or end edge of the layout direction it sits in,
/// instead of a hard-coded `.left` / `.right` (ENG-57144).
final class KitEdgeAlignedLabel: UILabel {
    let edge: KitTextEdge

    init(edge: KitTextEdge) {
        self.edge = edge
        super.init(frame: .zero)
        textAlignment = .natural
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    override func drawText(in rect: CGRect) {
        let textWidth = textRect(forBounds: rect, limitedToNumberOfLines: numberOfLines).width
        super.drawText(in: edge.rect(narrowing: rect,
                                     toTextWidth: textWidth,
                                     isRightToLeft: effectiveUserInterfaceLayoutDirection == .rightToLeft))
    }

    /// The direction is pushed into the label after it is created; draw again so the text moves with it.
    override var semanticContentAttribute: UISemanticContentAttribute {
        didSet { setNeedsDisplay() }
    }
}

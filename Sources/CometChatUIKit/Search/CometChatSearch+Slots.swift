import UIKit
import CometChatSDK
import CometChatCore

// The eleven row slots — surface.md §5.5.
//
// v5's eleven closures and Android's eleven listeners map one to one. **v5's name is the member**;
// Android's alias name, where it differs, is a twin setter. The closure shape is v5's
// `(Model) -> UIView`, not Android's `createView`/`bindView` pair: that pair exists because a
// `RecyclerView` holder is created once and bound many times, which has no UIKit analogue, and
// Android's own change-detection for it is dead (android.md D-17).
//
// **All eleven are consulted**, which is D9 correcting v5's nine dead slots. Each is read at
// configure time rather than at registration time, which is also what sidesteps Android's
// set-after-populate defect: a slot registered after the first results still takes effect,
// because `reloadData()` runs on every setter.

/// Where the eleven live. A reference box, so the screen carries one stored property instead of
/// eleven and every setter is a one-liner.
final class SearchSlots {
    var conversationItem: ((CometChatSDK.Conversation) -> UIView)?
    var conversationLeading: ((CometChatSDK.Conversation) -> UIView)?
    var conversationTitle: ((CometChatSDK.Conversation) -> UIView)?
    var conversationSubtitle: ((CometChatSDK.Conversation) -> UIView)?
    var conversationTrailing: ((CometChatSDK.Conversation) -> UIView)?
    var message: ((BaseMessage) -> UIView)?
    var image: ((MediaMessage) -> UIView)?
    var video: ((MediaMessage) -> UIView)?
    var audio: ((MediaMessage) -> UIView)?
    var document: ((MediaMessage) -> UIView)?
    var link: ((TextMessage) -> UIView)?

    /// Whether any conversation **section** slot is set. The whole-row slot shadows all four, so
    /// the row only needs to ask this when that one is absent.
    var hasConversationSectionSlot: Bool {
        conversationLeading != nil || conversationTitle != nil
            || conversationSubtitle != nil || conversationTrailing != nil
    }
}

// MARK: - The eleven as readable properties, under v5's names

/// > `@objc` throughout, which [surface.md](../../../plans/ios-uikit-v6-search/surface.md) §5.5
/// > does not ask for: it lists these as plain `public func`. `CometChatConversations` ships its
/// > equivalent slot as `@objc` (`setWithListItemView:` in
/// > `Apps/Harness/Harness/Shared/ObjCCompatibilityCheck.m`), v5's Search exposed its eleven to
/// > Objective-C, and this toolkit exists so a v5 app compiles — an Objective-C host that cannot
/// > install a row view has lost a capability it had. Every closure here is
/// > ObjC-representable, so the only cost is the `setWith…` spelling.
extension CometChatSearch {

    /// Replaces the whole conversation row. After this the four section slots are **not
    /// consulted**, as Android has it.
    @objc public var listItemViewForConversation: ((CometChatSDK.Conversation) -> UIView)? {
        get { slots.conversationItem }
        set { slots.conversationItem = newValue; reloadData() }
    }

    /// The avatar slot.
    @objc public var leadingViewForConversation: ((CometChatSDK.Conversation) -> UIView)? {
        get { slots.conversationLeading }
        set { slots.conversationLeading = newValue; reloadData() }
    }

    /// The title slot.
    @objc public var titleViewForConversation: ((CometChatSDK.Conversation) -> UIView)? {
        get { slots.conversationTitle }
        set { slots.conversationTitle = newValue; reloadData() }
    }

    /// The subtitle slot.
    @objc public var subtitleViewForConversation: ((CometChatSDK.Conversation) -> UIView)? {
        get { slots.conversationSubtitle }
        set { slots.conversationSubtitle = newValue; reloadData() }
    }

    /// The date + badge slot.
    @objc public var tailViewForConversation: ((CometChatSDK.Conversation) -> UIView)? {
        get { slots.conversationTrailing }
        set { slots.conversationTrailing = newValue; reloadData() }
    }

    /// The text row. v5's slot also covered the card row; Android's covers `TextMessage` **and
    /// everything unmatched**, which is the wider reach and the one that wins — an `Action`, a
    /// `Card`, a custom or interactive message all land in the text row (register S1).
    @objc public var listItemViewForMessage: ((BaseMessage) -> UIView)? {
        get { slots.message }
        set { slots.message = newValue; reloadData() }
    }

    /// The photo row.
    @objc public var listItemViewForImage: ((MediaMessage) -> UIView)? {
        get { slots.image }
        set { slots.image = newValue; reloadData() }
    }

    /// The video row. v5 invoked this one for photos too, and that is fixed at v5 head.
    @objc public var listItemViewForVideo: ((MediaMessage) -> UIView)? {
        get { slots.video }
        set { slots.video = newValue; reloadData() }
    }

    /// The audio row.
    @objc public var listItemViewForAudio: ((MediaMessage) -> UIView)? {
        get { slots.audio }
        set { slots.audio = newValue; reloadData() }
    }

    /// The document row.
    @objc public var listItemViewForDocument: ((MediaMessage) -> UIView)? {
        get { slots.document }
        set { slots.document = newValue; reloadData() }
    }

    /// The link row.
    ///
    /// **`TextMessage`, not v5's `MediaMessage`.** v5 typed this slot `(MediaMessage) -> UIView`
    /// although a `TextMessage` is what reaches the cell — so the closure could never be called
    /// with anything it declared. Android types it `TextMessage` and Android's type wins; a v5
    /// closure will not compile, which is the point.
    @objc public var listItemViewForLink: ((TextMessage) -> UIView)? {
        get { slots.link }
        set { slots.link = newValue; reloadData() }
    }
}

// MARK: - The eleven as fluent setters, plus Android's seven alias twins

extension CometChatSearch {

    @objc @discardableResult
    public func set(listItemViewForConversation slot: @escaping (CometChatSDK.Conversation)
                        -> UIView) -> Self {
        listItemViewForConversation = slot
        return self
    }

    /// Android's alias for the same slot (`K:2396`).
    @objc @discardableResult
    public func set(conversationItemView slot: @escaping (CometChatSDK.Conversation)
                        -> UIView) -> Self {
        listItemViewForConversation = slot
        return self
    }

    @objc @discardableResult
    public func set(leadingViewForConversation slot: @escaping (CometChatSDK.Conversation)
                        -> UIView) -> Self {
        leadingViewForConversation = slot
        return self
    }

    @objc @discardableResult
    public func set(titleViewForConversation slot: @escaping (CometChatSDK.Conversation)
                        -> UIView) -> Self {
        titleViewForConversation = slot
        return self
    }

    @objc @discardableResult
    public func set(subtitleViewForConversation slot: @escaping (CometChatSDK.Conversation)
                        -> UIView) -> Self {
        subtitleViewForConversation = slot
        return self
    }

    @objc @discardableResult
    public func set(tailViewForConversation slot: @escaping (CometChatSDK.Conversation)
                        -> UIView) -> Self {
        tailViewForConversation = slot
        return self
    }

    // The four conversation **section** slots get no alias: Android ships aliases for the item
    // slots only, and inventing `conversationLeadingView` as a second name would be API we made
    // up (surface.md §8).

    @objc @discardableResult
    public func set(listItemViewForMessage slot: @escaping (BaseMessage) -> UIView) -> Self {
        listItemViewForMessage = slot
        return self
    }

    @objc @discardableResult
    public func set(textMessageItemView slot: @escaping (BaseMessage) -> UIView) -> Self {
        listItemViewForMessage = slot
        return self
    }

    @objc @discardableResult
    public func set(listItemViewForImage slot: @escaping (MediaMessage) -> UIView) -> Self {
        listItemViewForImage = slot
        return self
    }

    @objc @discardableResult
    public func set(imageMessageItemView slot: @escaping (MediaMessage) -> UIView) -> Self {
        listItemViewForImage = slot
        return self
    }

    @objc @discardableResult
    public func set(listItemViewForVideo slot: @escaping (MediaMessage) -> UIView) -> Self {
        listItemViewForVideo = slot
        return self
    }

    @objc @discardableResult
    public func set(videoMessageItemView slot: @escaping (MediaMessage) -> UIView) -> Self {
        listItemViewForVideo = slot
        return self
    }

    @objc @discardableResult
    public func set(listItemViewForAudio slot: @escaping (MediaMessage) -> UIView) -> Self {
        listItemViewForAudio = slot
        return self
    }

    @objc @discardableResult
    public func set(audioMessageItemView slot: @escaping (MediaMessage) -> UIView) -> Self {
        listItemViewForAudio = slot
        return self
    }

    @objc @discardableResult
    public func set(listItemViewForDocument slot: @escaping (MediaMessage) -> UIView) -> Self {
        listItemViewForDocument = slot
        return self
    }

    @objc @discardableResult
    public func set(documentMessageItemView slot: @escaping (MediaMessage) -> UIView) -> Self {
        listItemViewForDocument = slot
        return self
    }

    @objc @discardableResult
    public func set(listItemViewForLink slot: @escaping (TextMessage) -> UIView) -> Self {
        listItemViewForLink = slot
        return self
    }

    @objc @discardableResult
    public func set(linkMessageItemView slot: @escaping (TextMessage) -> UIView) -> Self {
        listItemViewForLink = slot
        return self
    }
}

// MARK: - Consulting them

extension CometChatSearch {

    /// The slot for a conversation row, if any, already invoked.
    ///
    /// Returns `nil` when the raw SDK object is gone — the row left between render and tap — and
    /// the built-in row is then what draws. The slots speak SDK types because v5's did and
    /// because that is what an integrator's existing closure takes.
    func applyConversationSlots(to cell: CometChatSearchListItem, row: ChatConversation) {
        guard slots.conversationItem != nil || slots.hasConversationSectionSlot,
              let raw = store.sdkConversation(for: row.id) else { return }
        if let whole = slots.conversationItem {
            cell.install(wholeRow: whole(raw))
            return
        }
        if let slot = slots.conversationLeading { cell.install(slot(raw), in: cell.leadingBox) }
        if let slot = slots.conversationTitle { cell.install(slot(raw), in: cell.titleBox) }
        if let slot = slots.conversationSubtitle { cell.install(slot(raw), in: cell.subtitleBox) }
        if let slot = slots.conversationTrailing { cell.install(slot(raw), in: cell.tailBox) }
    }

    /// The slot for a message row, if any, already invoked. Message rows have **no sub-slots** in
    /// either source, so this is all or nothing.
    func applyMessageSlot(to cell: CometChatSearchListItem, entry: SearchMessageEntry) {
        guard let raw = store.sdkMessage(for: entry.id) else { return }
        let media = raw as? MediaMessage
        let replacement: UIView? = switch entry {
        case .text: slots.message?(raw)
        // No fall-through to the text slot: Android picks one view type per row and a link row
        // asks the link slot only.
        case .link: (raw as? TextMessage).flatMap { message in slots.link?(message) }
        case .image: media.flatMap { message in slots.image?(message) }
        case .video: media.flatMap { message in slots.video?(message) }
        case .audio: media.flatMap { message in slots.audio?(message) }
        case .document: media.flatMap { message in slots.document?(message) }
        }
        guard let replacement else { return }
        cell.install(wholeRow: replacement)
    }
}

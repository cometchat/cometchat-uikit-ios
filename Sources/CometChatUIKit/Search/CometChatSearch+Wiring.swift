import UIKit
import CometChatSDK
import CometChatCore

// Wiring and data (surface.md §5.1), the imperative getters (§5.2), the callbacks (§5.6), the
// text surface (§5.7) and v5's own members (§5.8).

// MARK: - §5.1 Wiring and data

extension CometChatSearch {

    /// The injected store. Not `@objc` — it is generic over nothing but it is `@Observable` and
    /// its methods are `async`, as `CometChatConversations.conversationsStore` is.
    public var searchStore: SearchStore { store }

    /// Which halves may be searched. **Not section order** — sections are fixed Chats → Messages.
    public var searchScopes: [SearchScope] {
        get { store.searchScopes }
        set { store.searchScopes = newValue; reloadData() }
    }

    /// Which chips exist, and in what order.
    public var searchFilters: [SearchFilter] {
        get { store.searchFilters }
        set { store.searchFilters = newValue; reloadData() }
    }

    /// The set restored when the last selected chip is deselected. Android keeps it private;
    /// v5 exposes it, and v5's surface is the one a migrating app compiles against.
    public var originalFilterItems: [SearchFilter] {
        get { store.searchFilters }
        set { store.searchFilters = newValue; reloadData() }
    }

    /// Pre-selects one chip. A no-op when it is absent from `searchFilters`, as Android.
    public var initialSearchFilter: SearchFilter? {
        get { store.initialSearchFilter }
        set { store.initialSearchFilter = newValue; reloadData() }
    }

    /// v5's object form of the scope. `user` wins when both are set, as v5 (`V5:247-253`).
    @objc public var user: CometChatSDK.User? {
        get { userValue }
        set {
            userValue = newValue
            groupValue = nil
            store.uid = newValue?.uid
            store.guid = nil
            applyScopePlaceholder(name: newValue?.name)
            reloadData()
        }
    }

    @objc public var group: CometChatSDK.Group? {
        get { groupValue }
        set {
            groupValue = newValue
            userValue = nil
            store.guid = newValue?.guid
            store.uid = nil
            applyScopePlaceholder(name: newValue?.name)
            reloadData()
        }
    }

    /// Android's id form of the same two.
    @objc @discardableResult public func set(uid: String?) -> Self {
        userValue = nil
        groupValue = nil
        store.uid = uid
        store.guid = nil
        applyScopePlaceholder(name: nil)
        reloadData()
        return self
    }

    @objc @discardableResult public func set(guid: String?) -> Self {
        userValue = nil
        groupValue = nil
        store.guid = guid
        store.uid = nil
        applyScopePlaceholder(name: nil)
        reloadData()
        return self
    }

    /// The integrator's conversations builder, as a **factory** (plan §7a D25): a request builder
    /// is consumed by building, so handing the store one instance would give every page the same
    /// pagination cursor.
    @discardableResult
    public func set(conversationsRequestBuilder factory:
                        @escaping () -> ConversationRequest.ConversationRequestBuilder) -> Self {
        store.conversationsRequestBuilder = factory
        return self
    }

    @discardableResult
    public func set(messagesRequestBuilder factory:
                        @escaping () -> MessagesRequest.MessageRequestBuilder) -> Self {
        store.messagesRequestBuilder = factory
        return self
    }

    /// Conversation rows and the sticky day header, and **nothing else**: a message row's date is
    /// the mapper's fixed pattern (register S8, copied from Android).
    public var dateTimeFormatter: (any CometChatDateTimeFormatter)? {
        get { dateTimeFormatterValue ?? Self.dateTimeFormatter }
        set { dateTimeFormatterValue = newValue; reloadData() }
    }

    /// v5's static default, which each new screen reads through.
    ///
    /// v5's instance seeded itself from `CometChatConversations.dateTimeFormatter` rather than
    /// from this one, which is why setting Search's static did nothing. Corrected: this is what
    /// an unset instance falls back to.
    @MainActor
    public static var dateTimeFormatter: (any CometChatDateTimeFormatter)?

    /// How a conversation row's date reads, with the fallbacks applied.
    func conversationDateText(_ date: Date) -> String {
        ConversationDateText.string(for: date, formatter: dateTimeFormatter)
    }
}

// MARK: - §5.2 Imperative control and getters

extension CometChatSearch {

    /// Reads through to the store, so there is no second copy to go stale.
    public func getSelectedFilters() -> Set<SearchFilter> { store.chips.selected }

    /// SDK models out, as both Android and v5 hand back. A row whose raw object is gone is
    /// dropped rather than faked.
    public func getConversations() -> [CometChatSDK.Conversation] {
        store.results.conversations.compactMap { store.sdkConversation(for: $0.id) }
    }

    public func getMessages() -> [BaseMessage] {
        store.results.messages.compactMap { store.sdkMessage(for: $0.id) }
    }
}

// MARK: - §5.6 Callbacks

extension CometChatSearch {

    /// Android's primary names, as fluent setters beside the delegate.
    @discardableResult
    public func set(onConversationClick handler:
                        @escaping (CometChatSDK.Conversation, IndexPath) -> Void) -> Self {
        onConversationClicked = handler
        return self
    }

    @discardableResult
    public func set(onMessageClick handler: @escaping (BaseMessage) -> Void) -> Self {
        onMessageClicked = handler
        return self
    }

    @discardableResult
    public func set(onBackPress handler: @escaping () -> Void) -> Self {
        onBackPressed = handler
        return self
    }

    /// Android's alias twin for the same one (`K:2441`).
    @discardableResult
    public func set(onBackPressListener handler: @escaping () -> Void) -> Self {
        onBackPressed = handler
        return self
    }

    /// Entered `.error` — which means **both** halves failed. One half failing is `.content`
    /// with that section simply absent, and raises nothing.
    @discardableResult
    public func set(onError handler: @escaping (NSError) -> Void) -> Self {
        onErrorHandler = handler
        return self
    }

    /// Every emission, the empty ones from `clear()` included — as the Kotlin View toolkit does.
    @discardableResult
    public func set(onLoadConversations handler:
                        @escaping ([CometChatSDK.Conversation]) -> Void) -> Self {
        onLoadConversationsHandler = handler
        return self
    }

    @discardableResult
    public func set(onLoadMessages handler: @escaping ([BaseMessage]) -> Void) -> Self {
        onLoadMessagesHandler = handler
        return self
    }

    @discardableResult
    public func set(onEmpty handler: @escaping () -> Void) -> Self {
        onEmptyHandler = handler
        return self
    }

    /// Subscribes the screen's handlers and its delegate to the store. One place, called once
    /// from `viewDidLoad`, so a handler set later still fires — the closures are read at emission
    /// time, not captured here.
    func wireStoreCallbacks() {
        store.onError = { [weak self] error in
            guard let self else { return }
            let nsError = NSError(domain: "com.cometchat.search", code: 0,
                                  userInfo: [NSLocalizedDescriptionKey: error.message,
                                             "code": error.code])
            onErrorHandler?(nsError)
            searchDelegate?.onError?(error: nsError)
        }
        store.onLoadConversations = { [weak self] rows in
            guard let self else { return }
            let raw = rows.compactMap { store.sdkConversation(for: $0.id) }
            onLoadConversationsHandler?(raw)
            searchDelegate?.onLoadConversations?(conversations: raw)
        }
        store.onLoadMessages = { [weak self] entries in
            guard let self else { return }
            let raw = entries.compactMap { store.sdkMessage(for: $0.id) }
            onLoadMessagesHandler?(raw)
            searchDelegate?.onLoadMessages?(messages: raw)
        }
        store.onEmpty = { [weak self] in
            guard let self else { return }
            onEmptyHandler?()
            searchDelegate?.onEmpty?()
        }
    }

    /// The back chevron. v5's Search draws none of its own — the host's navigation item owns it —
    /// so this is raised from the one the screen installs when it is pushed without one.
    @objc func backPressed() {
        onBackPressed?()
        searchDelegate?.onBackPress?()
    }
}

// MARK: - §5.7 Text, formatting and the hint

extension CometChatSearch {

    /// **Replaces** the default pair, as Android does — after which `setMentionAllLabel`
    /// configures a formatter that is no longer in the chain and does nothing (plan D12, copied
    /// and registered).
    @discardableResult
    public func set(textFormatters formatters: [any CometChatTextFormatter]) -> Self {
        store.textFormatters = formatters
        reloadData()
        return self
    }

    /// No-ops when either argument is empty, as Android does.
    @objc @discardableResult
    public func setMentionAllLabel(_ id: String, _ label: String) -> Self {
        store.setMentionAllLabel(id: id, label: label)
        reloadData()
        return self
    }
}

// MARK: - §5.8 v5-only members

extension CometChatSearch {

    /// The style every new screen copies.
    @MainActor
    @objc public static var style: SearchStyle {
        get { SearchStyle.default }
        set { SearchStyle.default = newValue }
    }

    /// v5's group-type glyphs.
    @objc public var privateGroupIcon: UIImage? {
        get { privateGroupIconValue }
        set { privateGroupIconValue = newValue; reloadData() }
    }

    @objc public var protectedGroupIcon: UIImage? {
        get { protectedGroupIconValue }
        set { protectedGroupIconValue = newValue; reloadData() }
    }

    // `disableTyping`, `disableSoundForMessages` and `customSoundForMessages` are **dropped, not
    // carried** (plan §7a D19): they are absent from Android's Search in both toolkits and are in
    // v5 only because a component skeleton was copy-pasted. The whole cost is a v5 app that sets
    // them — and setting them does nothing today.

    /// **Inert and deprecated.** v5 gated subtitle highlighting on this static and never wrote
    /// it, so the highlight never ran in a shipped app (register S23). D9 highlights titles and
    /// subtitles unconditionally, which leaves this with nothing to gate.
    @available(*, deprecated, message: "Highlighting is unconditional; this gates nothing.")
    @MainActor
    @objc public static var sharedSearchKeyword: String?
}

// MARK: - The scoped placeholder

extension CometChatSearch {
    /// v5's "Search for <name>" / "Search in <name>" (`V5:247-253`) — the name from the object
    /// when it was given, fetched when only the id was. An integrator's `hintText` wins, and an
    /// unscoped search keeps the field's own "Search".
    func applyScopePlaceholder(name: String?) {
        guard hintTextValue == nil else { return }
        let uid = store.uid, guid = store.guid
        searchController.searchBar.placeholder =
            SearchScopeName.placeholder(uid: uid, guid: guid, name: name)
            ?? CometChatStrings.searchPlaceholder
        guard name == nil, uid != nil || guid != nil else { return }
        Task { @MainActor [weak self] in
            let fetched = await SearchScopeName.resolve(uid: uid, guid: guid)
            // Only if the scope has not moved on while the name was in flight.
            guard let self, fetched != nil, self.hintTextValue == nil,
                  self.store.uid == uid, self.store.guid == guid else { return }
            self.searchController.searchBar.placeholder =
                SearchScopeName.placeholder(uid: uid, guid: guid, name: fetched)
        }
    }
}

import Foundation
import CometChatSDK

// The request rewrite — plan §4, CometChatCore.md §3.3. **The only place either builder is
// configured.**
//
// Builders are FACTORIES here, not stored instances (plan §7a D25). The SDK's setters are
// non-optional — `set(searchKeyword:)` takes a `String`, `set(attachmentTypes:)` takes an array —
// so Android's "pass null to clear it" has no expression on iOS, and a stored builder would carry
// a keyword or a group restriction from one search into the next. Android clears each on every
// search; building fresh is the only way to reach the same place.

extension SearchStore {

    /// The page size for this search. **15 → 3 when text is present with no chip selected.**
    ///
    /// This flip is the whole cap mechanism: in preview mode a section holds three rows because
    /// three is what was fetched, "See More" pages by three, and any chip selection restores the
    /// full page and suppresses the footer. v5's `displayedConversationCount` /
    /// `displayedMessageCount` display caps are not ported — Android is the behaviour authority
    /// and the rendered result is the same three rows and the same footer, which is what v5's
    /// appearance pins.
    func limit(forText text: String, filters: Set<SearchFilter>) -> Int {
        !text.isEmpty && filters.isEmpty ? policy.previewPageSize : policy.pageSize
    }

    /// The conversations request.
    ///
    /// `set(unread:)` is applied **always**, as Android does — including `false`, which is why
    /// the Unread chip's absence is as explicit as its presence. `setConversationType` only for
    /// the Groups chip. The two AND into one request, which is what makes Unread + Groups mean
    /// "unread group conversations".
    func conversationsRequest(text: String, filters: Set<SearchFilter>) -> ConversationRequest {
        // The SDK's builder requires its limit at construction, so the page size goes in
        // here rather than through a setter.
        let pageSize = limit(forText: text, filters: filters)
        let builder = makeConversationsBuilder?()
            ?? ConversationRequest.ConversationRequestBuilder(limit: pageSize)
        _ = builder.set(limit: pageSize)
        // S2, copied: the keyword is attached only when the CONFIGURED scopes include
        // conversations, even though a chip may have overridden the mode to get here. So
        // `scopes = [.conversations]` plus Photos searches every image in the app.
        if !text.isEmpty, searchScopes.contains(.conversations) {
            _ = builder.set(searchKeyword: text)
        }
        _ = builder.set(unread: filters.contains(.unread))
        if filters.contains(.groups) {
            _ = builder.setConversationType(conversationType: .group)
        }
        return builder.build()
    }

    /// The messages request.
    ///
    /// **No `set(types:)`, ever.** Android never restricts the message type, which is why an
    /// unrestricted search surfaces action and card messages under the generic "Message" label —
    /// register S1, copied. On iOS "no restriction" is expressed by *not calling* the setter,
    /// because `set(types:)` takes a non-optional array and cannot be cleared.
    func messagesRequest(text: String, filters: Set<SearchFilter>) -> MessagesRequest {
        let builder = makeMessagesBuilder?() ?? MessagesRequest.MessageRequestBuilder()
        _ = builder.set(limit: limit(forText: text, filters: filters))
        _ = builder.hideDeletedMessages(hide: true)
        if let uid { _ = builder.set(uid: uid) }
        if let guid { _ = builder.set(guid: guid) }
        if !text.isEmpty, searchScopes.contains(.messages) || isContextual {
            _ = builder.set(searchKeyword: text)
        }
        // Links OVERRIDES the attachment types rather than joining them: it is a family of one
        // and it asks a different question of the backend.
        if filters.contains(.links) {
            _ = builder.has(links: true)
        } else {
            let types = Self.attachmentTypes(for: filters)
            if !types.isEmpty { _ = builder.set(attachmentTypes: types) }
        }
        return builder.build()
    }

    /// The message chips OR into one attachment-type list. Within a family they combine, so
    /// Photos + Videos is `[.image, .video]` and Documents + Audio is `[.audio, .file]`.
    static func attachmentTypes(for filters: Set<SearchFilter>) -> [CometChat.AttachmentType] {
        var types: [CometChat.AttachmentType] = []
        if filters.contains(.photos) { types.append(.image) }
        if filters.contains(.videos) { types.append(.video) }
        if filters.contains(.audio) { types.append(.audio) }
        if filters.contains(.documents) { types.append(.file) }
        return types
    }
}

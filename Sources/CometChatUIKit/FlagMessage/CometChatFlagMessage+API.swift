import UIKit
import CometChatSDK
import CometChatCore

// The flag-message dialog's fluent setters (report/CometChatUIKit.md §6) — v5's `set(…)` idiom,
// `@discardableResult`, returning `Self`. Kotlin's five text setters, its reasons and its three
// listeners; v5's message id and style; the header's `set(store:)`. No alias (batch §6.1 A1):
// the class is v5's `CometChatFlagMessage`.

extension CometChatFlagMessage {

    /// The message being reported — v5's `messageId`.
    @discardableResult @objc
    public func set(messageId: Int) -> Self {
        self.messageId = messageId
        rebuildStoreIfOwned()
        return self
    }

    /// The reasons, already fetched — nothing is fetched. Replaces the dialog's own store
    /// (a store passed to ``set(store:)`` is kept).
    @discardableResult
    public func set(reasons: [FlagReason]) -> Self {
        self.reasons = reasons
        rebuildStoreIfOwned()
        return self
    }

    /// This dialog's style.
    @discardableResult @objc
    public func set(style: FlagMessageStyle) -> Self {
        self.style = style
        return self
    }

    /// Drives the dialog with `store` — to seed it, share it or supply a subclass. It starts when
    /// the dialog loads.
    @discardableResult
    public func set(store: CometChatFlagMessageStore) -> Self {
        adopt(store)
        return self
    }

    /// Replaces the title, "Report". An empty string draws an empty title.
    @discardableResult @objc
    public func set(title: String?) -> Self {
        titleText = title
        applyTexts()
        return self
    }

    /// Replaces the line under the title.
    @discardableResult @objc
    public func set(description: String?) -> Self {
        descriptionText = description
        applyTexts()
        return self
    }

    /// Replaces the remark field's placeholder.
    @discardableResult @objc
    public func set(remarkHint: String?) -> Self {
        self.remarkHint = remarkHint
        applyTexts()
        return self
    }

    /// Replaces Cancel's title.
    @discardableResult @objc
    public func set(cancelButtonText: String?) -> Self {
        self.cancelButtonText = cancelButtonText
        applyTexts()
        return self
    }

    /// Replaces Report's title.
    @discardableResult @objc
    public func set(reportButtonText: String?) -> Self {
        self.reportButtonText = reportButtonText
        applyTexts()
        return self
    }

    /// Report was tapped with a reason selected: you submit, with the SDK's `FlagDetail`, and the
    /// dialog does nothing else. `nil` (and no delegate) — the dialog submits itself.
    @discardableResult
    public func set(onReport: ((FlagDetail) -> Void)?) -> Self {
        self.onReport = onReport
        return self
    }

    /// Cancel was tapped: you dismiss. `nil` (and no delegate) — the dialog dismisses itself.
    @discardableResult
    public func set(onCancel: (() -> Void)?) -> Self {
        self.onCancel = onCancel
        return self
    }

    /// The X was tapped: you dismiss. `nil` (and no delegate) — the dialog dismisses itself.
    @discardableResult
    public func set(onClose: (() -> Void)?) -> Self {
        self.onClose = onClose
        return self
    }

    /// The reasons fetch failed, or the dialog's own submit did.
    @discardableResult
    public func set(onError: ((NSError) -> Void)?) -> Self {
        self.onError = onError
        return self
    }
}

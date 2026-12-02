import UIKit
import CometChatSDK
import CometChatCore

// The fluent surface, v5's names (`CometChatMessageInformation.swift:420-450` on master-v5). Every
// setter writes its field and then re-renders — never the reverse (traps.md: a setter that touches
// `self.view` forces `viewDidLoad` before the field is set).

extension CometChatMessageInformation {

    /// The inspected message — v5's `set(message:)`, Android's `setMessage`. A one-to-one message's
    /// rows are drawn at once (KMI `:469-473`); a group's receipts are fetched. The bubble is
    /// rendered from the templates and formatters set **before** this call (MI14).
    @discardableResult
    @objc public func set(message: BaseMessage) -> Self {
        self.message = message
        messageInformationStore.setMessage(message)
        if isViewLoaded {
            buildBubbleView()
            renderCurrentState()
        }
        return self
    }

    /// Replaces the store — v5's `viewModel`, Android's `setViewModel`. A store already holding an
    /// error reports it (MI7). Not `@objc`: the store is Swift-only.
    @discardableResult
    public func set(store: CometChatMessageInformationStore) -> Self {
        replaceStore(store)
        return self
    }

    /// The bubble's templates, replacing any set before — the UIKit list's vocabulary. Read on the
    /// next ``set(message:)`` (MI14, copied).
    @discardableResult
    public func set(templates: [CometChatMessageTemplate]) -> Self {
        self.templates = templates
        return self
    }

    /// Adds one template; the last for a kind wins. Read on the next ``set(message:)`` (MI14).
    @discardableResult
    public func add(template: CometChatMessageTemplate) -> Self {
        templates.append(template)
        return self
    }

    /// The bubble's text formatters. Read on the next ``set(message:)`` (MI14).
    @discardableResult
    public func set(textFormatters: [any CometChatTextFormatter]) -> Self {
        self.textFormatters = textFormatters
        return self
    }

    /// The navigation title — v5's `title`, Android's `setToolBarTitleText`.
    @discardableResult
    @objc public func set(title: String) -> Self {
        self.title = title
        return self
    }

    /// Replaces the bubble header with the host's view, as given — no container, no insets (v5
    /// `:182-184`, `:434-437`).
    @discardableResult
    @objc public func setBubbleView(bubbleView: @escaping (_ message: BaseMessage) -> UIView) -> Self {
        self.bubbleView = bubbleView
        if isViewLoaded { buildBubbleView() }
        return self
    }

    /// Replaces each row's content (v5 `:440-443`; MI-D2). The receipt is the SDK's type, rebuilt
    /// from the row's value, so a v5 closure compiles unchanged.
    @discardableResult
    public func setListItemView(listItemView: @escaping (_ message: BaseMessage, _ receipt: MessageReceipt) -> UIView) -> Self {
        self.listItemView = listItemView
        reloadData()
        return self
    }

    /// Called for every error — a stale one included when a reused store is set (MI7). v5 stored
    /// this closure and never called it (MI-V3).
    @discardableResult
    public func setOnError(onError: @escaping (_ error: CometChatException) -> Void) -> Self {
        self.onError = onError
        return self
    }
}

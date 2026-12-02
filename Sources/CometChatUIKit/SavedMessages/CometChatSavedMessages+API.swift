import UIKit
import CometChatSDK
import CometChatCore

// The fluent surface — v5's `CometChatSavedMessages + Properties` (V5P), with the Kotlin View
// toolkit's three setter names as twins (savedmessages/surface.md §5.2). Every setter writes its
// field first and only then touches the table (traps.md: a setter that touches `self.view` forces
// `viewDidLoad`).

extension CometChatSavedMessages {

    /// v5's name (V5P `:49`): a row was tapped, with the SDK message behind it.
    @discardableResult
    @objc public func set(onMessageClicked: @escaping (BaseMessage) -> Void) -> Self {
        self.onMessageClicked = onMessageClicked
        return self
    }

    /// Kotlin's `setOnMessageClickListener` (KSM `:106`) — the twin of ``set(onMessageClicked:)``.
    @discardableResult
    @objc public func set(onMessageClick: @escaping (BaseMessage) -> Void) -> Self {
        set(onMessageClicked: onMessageClick)
    }

    /// v5's name: the chevron. Unset, it pops (SM-D14, §6.1 A14).
    @discardableResult
    @objc public func set(onBack: @escaping () -> Void) -> Self {
        onBackHandler = onBack
        return self
    }

    /// Kotlin's `setOnBackClickListener` (KSM `:111`) — the twin of ``set(onBack:)``.
    @discardableResult
    @objc public func set(onBackClick: @escaping () -> Void) -> Self {
        set(onBack: onBackClick)
    }

    /// The preview's chain (V5P `:85`; KSM `:119`) — **replaces** Android's default mentions
    /// formatter; an empty array asks for none.
    @discardableResult
    public func set(textFormatters: [any CometChatTextFormatter]) -> Self {
        self.textFormatters = textFormatters
        if isViewLoaded { reloadData() }
        return self
    }

    /// v5's (V5P `:79`).
    @discardableResult
    @objc public func set(style: SavedMessagesStyle) -> Self {
        self.style = style
        if isViewLoaded { setupStyle() }
        return self
    }

    /// **Tier A** (V5P `:55`; SM-D11): a **load** failure, as v5's exception type. A failed
    /// unsave reaches nobody (SM-SV9).
    @discardableResult
    @objc public func set(onError: @escaping (CometChatException) -> Void) -> Self {
        onErrorHandler = onError
        return self
    }

    /// **Tier A** (V5P `:61`): the rows once loaded — `[]` on an empty load.
    @discardableResult
    @objc public func set(onLoad: @escaping ([BaseMessage]) -> Void) -> Self {
        onLoadHandler = onLoad
        return self
    }

    /// **Tier A** (V5P `:67`).
    @discardableResult
    @objc public func set(onEmpty: @escaping () -> Void) -> Self {
        onEmptyHandler = onEmpty
        return self
    }

    /// **Tier A** (V5P `:73`): hides the trailing swipe — the only unsave trigger.
    @discardableResult
    @objc public func set(hideUnsaveOption: Bool) -> Self {
        self.hideUnsaveOption = hideUnsaveOption
        return self
    }
}

import SwiftUI

// Modifier-based slot injection for the message composer — the same contract as
// UserSlots.swift, namespaced `cometChatMessageComposer*`. Compose has these as
// parameters only (MC:267-273); the modifiers are the blueprint's API shape (E3) and
// change nothing unless an integrator uses them:
//
//   · these ADD to the initialiser parameters and never replace them
//   · an explicit initialiser argument WINS over a modifier
//
// The eight slots: Compose's seven, plus `trailingToolbarContent` (MC:458).

/// `(onClick, isActive, isAIGenerating)` — the Kit does not gate `onClick` on
/// `isActive` (MC:1670-1691; android-bugs #12).
public typealias ComposerSendButtonView = (_ onClick: @escaping () -> Void,
                                           _ isActive: Bool,
                                           _ isAIGenerating: Bool) -> AnyView
/// `(onAttachmentClick, onVoiceRecordClick)` — replaces the attachment button and its
/// menu (MC:1354-1358; android-bugs #11).
public typealias ComposerSecondaryButtonView = (_ onAttachmentClick: @escaping () -> Void,
                                                _ onVoiceRecordClick: @escaping () -> Void) -> AnyView
/// `(user, group, idMap)` — replaces the sticker **and** the mic (MC:1619-1620).
public typealias ComposerAuxiliaryButtonView = (_ user: ChatUser?, _ group: ChatGroup?,
                                                _ idMap: [String: String]) -> AnyView
/// `(message, onClose)` — the edit or reply preview.
public typealias ComposerPreviewView = (_ message: ComposerMessagePreview,
                                        _ onClose: @escaping () -> Void) -> AnyView
/// Given the live input — renders only while the formatting toolbar shows (MC:1892-1894).
public typealias ComposerTrailingToolbarContent = (_ input: any ComposerInputController) -> AnyView

extension EnvironmentValues {
    /// The header slot set by `cometChatMessageComposerHeaderView(_:)`.
    @Entry public var cometChatMessageComposerHeaderView: (() -> AnyView)?
    /// The footer slot set by `cometChatMessageComposerFooterView(_:)`.
    @Entry public var cometChatMessageComposerFooterView: (() -> AnyView)?
    /// The send-button slot set by `cometChatMessageComposerSendButtonView(_:)`.
    @Entry public var cometChatMessageComposerSendButtonView: ComposerSendButtonView?
    /// The attachment-button slot set by `cometChatMessageComposerSecondaryButtonView(_:)`.
    @Entry public var cometChatMessageComposerSecondaryButtonView: ComposerSecondaryButtonView?
    /// The sticker-and-mic slot set by `cometChatMessageComposerAuxiliaryButtonView(_:)`.
    @Entry public var cometChatMessageComposerAuxiliaryButtonView: ComposerAuxiliaryButtonView?
    /// The edit-preview slot set by `cometChatMessageComposerEditPreviewView(_:)`.
    @Entry public var cometChatMessageComposerEditPreviewView: ComposerPreviewView?
    /// The reply-preview slot set by `cometChatMessageComposerReplyPreviewView(_:)`.
    @Entry public var cometChatMessageComposerReplyPreviewView: ComposerPreviewView?
    /// The toolbar's trailing content set by `cometChatMessageComposerTrailingToolbarContent(_:)`.
    @Entry public var cometChatMessageComposerTrailingToolbarContent: ComposerTrailingToolbarContent?
}

extension EnvironmentValues {
    /// The centre the composer hears keyboard-frame changes on (MC:646-655). Package-only:
    /// a test seam, never public surface.
    @Entry package var composerKeyboardNotificationCenter: NotificationCenter = .default
}

extension View {

    /// Adds a view above the composer box (MC:1116).
    public func cometChatMessageComposerHeaderView<V: View>(
        @ViewBuilder _ content: @escaping () -> V
    ) -> some View {
        environment(\.cometChatMessageComposerHeaderView) { AnyView(content()) }
    }

    /// Adds a view below the composer box, above the sticker keyboard (MC:1901).
    public func cometChatMessageComposerFooterView<V: View>(
        @ViewBuilder _ content: @escaping () -> V
    ) -> some View {
        environment(\.cometChatMessageComposerFooterView) { AnyView(content()) }
    }

    /// Replaces the send button. `onClick` is not gated on `isActive`.
    public func cometChatMessageComposerSendButtonView<V: View>(
        @ViewBuilder _ content: @escaping (_ onClick: @escaping () -> Void, _ isActive: Bool,
                                           _ isAIGenerating: Bool) -> V
    ) -> some View {
        environment(\.cometChatMessageComposerSendButtonView) { AnyView(content($0, $1, $2)) }
    }

    /// Replaces the attachment button and its menu.
    public func cometChatMessageComposerSecondaryButtonView<V: View>(
        @ViewBuilder _ content: @escaping (_ onAttachmentClick: @escaping () -> Void,
                                           _ onVoiceRecordClick: @escaping () -> Void) -> V
    ) -> some View {
        environment(\.cometChatMessageComposerSecondaryButtonView) { AnyView(content($0, $1)) }
    }

    /// Replaces the sticker and mic buttons.
    public func cometChatMessageComposerAuxiliaryButtonView<V: View>(
        @ViewBuilder _ content: @escaping (_ user: ChatUser?, _ group: ChatGroup?,
                                           _ idMap: [String: String]) -> V
    ) -> some View {
        environment(\.cometChatMessageComposerAuxiliaryButtonView) { AnyView(content($0, $1, $2)) }
    }

    /// Replaces the edit preview.
    public func cometChatMessageComposerEditPreviewView<V: View>(
        @ViewBuilder _ content: @escaping (_ message: ComposerMessagePreview,
                                           _ onClose: @escaping () -> Void) -> V
    ) -> some View {
        environment(\.cometChatMessageComposerEditPreviewView) { AnyView(content($0, $1)) }
    }

    /// Replaces the reply preview.
    public func cometChatMessageComposerReplyPreviewView<V: View>(
        @ViewBuilder _ content: @escaping (_ message: ComposerMessagePreview,
                                           _ onClose: @escaping () -> Void) -> V
    ) -> some View {
        environment(\.cometChatMessageComposerReplyPreviewView) { AnyView(content($0, $1)) }
    }

    /// Adds content at the end of the formatting toolbar, given the live input.
    public func cometChatMessageComposerTrailingToolbarContent<V: View>(
        @ViewBuilder _ content: @escaping (_ input: any ComposerInputController) -> V
    ) -> some View {
        environment(\.cometChatMessageComposerTrailingToolbarContent) { AnyView(content($0)) }
    }
}

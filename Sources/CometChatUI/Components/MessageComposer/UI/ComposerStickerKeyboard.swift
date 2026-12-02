import SwiftUI
import UIKit

// State 37 — the composer hosting the sticker keyboard (MC:1903-1929).
//
// Compose's behaviour, on v5's look:
//
// - The sticker button toggles the keyboard, unless `onStickerClick` returns `true`
//   (MC:1630-1638). Opening it hides the software keyboard first (MC:1632-1635).
// - Focusing the text closes it (MC:1542-1547, 1583-1585) — `textFocused(_:)`.
// - It sits below the footer, full width, as tall as the last software keyboard and at
//   least 296 pt (MC:646-655, 1912), and expands and fades in and out (MC:1904-1908).
// - A pick sends the sticker, then calls `onStickerSelected`; the keyboard stays open
//   (MC:1914-1924). Its errors go to `onError` (MC:1925-1927).
// - Nothing else closes it — not hiding the button, agent chat or recording
//   (android-bugs #85).
//
// Appearance is v5's compact composer's sticker panel: the keyboard straight below the
// compose box's 8 pt inset, edge to edge, in its own background
// (`CometChatCompactMessageComposer.swift:540, 1284-1346`).
//
// The pure layer cannot fetch: it renders the pure `CometChatStickerKeyboard` with the
// values it is given and reports the keyboard store's actions. Opening the keyboard
// gives up the text view's focus ON PURPOSE (plan D2) — the view itself is never
// rebuilt; `ComposerFocusTests` checks both.

extension CometChatMessageComposer {

    /// Compose's floor for the keyboard's height, and the height it starts from before a
    /// software keyboard was seen (MC:649, 1912 `296.dp`).
    static let stickerKeyboardMinHeight: CGFloat = 296

    /// MC:1912 — `lastKeyboardHeight.coerceAtLeast(296.dp)`.
    static func stickerKeyboardHeight(lastKeyboardHeight: CGFloat) -> CGFloat {
        max(lastKeyboardHeight, stickerKeyboardMinHeight)
    }

    /// MC:651-655 — a height is remembered only while a keyboard shows.
    static func nextKeyboardHeight(current: CGFloat, observed: CGFloat) -> CGFloat {
        observed > 0 ? observed : current
    }

    /// How much of the screen a keyboard frame covers — Compose's IME inset. A hiding
    /// keyboard's end frame lies below the screen and covers nothing. Without the
    /// screen (the notification's object), the frame's height.
    static func visibleKeyboardHeight(endFrame: CGRect, screenBounds: CGRect?) -> CGFloat {
        guard let screen = screenBounds else { return endFrame.height }
        return max(0, min(endFrame.height, screen.maxY - endFrame.minY))
    }

    /// What a tap on the sticker button does (MC:1630-1638).
    enum StickerTap: Equatable {
        /// `onStickerClick` returned `true`: nothing changes.
        case suppressed
        /// Hide the software keyboard, then open.
        case open
        case close
    }

    /// `onStickerClick` runs on every tap, first; `true` suppresses the toggle.
    static func stickerTap(isOpen: Bool, onStickerClick: (() -> Bool)?) -> StickerTap {
        if onStickerClick?() == true { return .suppressed }
        return isOpen ? .close : .open
    }

    // MARK: Actions

    /// The sticker button (MC:1630-1638).
    func stickerTapped() {
        switch Self.stickerTap(isOpen: showStickerKeyboard, onStickerClick: onStickerClick) {
        case .suppressed:
            return
        case .open:
            keyboardDismisser.dismiss()
            setStickerKeyboardOpen(true)
        case .close:
            setStickerKeyboardOpen(false)
        }
    }

    /// Compose's `AnimatedVisibility` (MC:1904-1908); a fade alone under Reduce Motion
    /// (D-46).
    func setStickerKeyboardOpen(_ open: Bool) {
        withAnimation(reduceMotion ? .easeInOut(duration: 0.15) : .easeInOut(duration: 0.25)) {
            showStickerKeyboard = open
        }
    }

    /// A sticker was picked: send it, then tell the integrator (MC:1914-1924). The
    /// keyboard stays open for the next one.
    func stickerPicked(_ sticker: Sticker) {
        onSendSticker?(sticker)
        onStickerSelected?(sticker)
    }

    /// Compose's keyboard reports every error state it shows, and one it appears in
    /// (SKC:114-118); the composer forwards it (MC:1925-1927).
    static func reportStickerKeyboardError(_ state: StickerKeyboardUIState,
                                           to report: ((CometChatError) -> Void)?) {
        if case .error(let error) = state { report?(error) }
    }

    /// MC:646-655.
    func keyboardFrameWillChange(_ notification: Notification) {
        if let animation = ComposerKeyboardAnimation(notification.userInfo) { keyboardAnimation = animation }
        guard let end = notification.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect else { return }
        let observed = Self.visibleKeyboardHeight(endFrame: end,
                                                  screenBounds: (notification.object as? UIScreen)?.bounds)
        let next = Self.nextKeyboardHeight(current: lastKeyboardHeight, observed: observed)
        if next != lastKeyboardHeight { lastKeyboardHeight = next }
    }

    // MARK: Region

    /// State 37 — below the footer (MC:1901-1929).
    @ViewBuilder
    func stickerKeyboard(_ s: ResolvedComposerStyle) -> some View {
        if showStickerKeyboard {
            CometChatStickerKeyboard(uiState: stickerKeyboardUIState,
                                     stickerSets: stickerSets,
                                     selectedSetIndex: selectedStickerSetIndex,
                                     style: stickerKeyboardStyle,
                                     onStickerClick: { stickerPicked($0) },
                                     onTabSelected: { onSelectStickerSet?($0) },
                                     onRetry: { onRetryStickers?() })
                .frame(maxWidth: .infinity)
                .frame(height: Self.stickerKeyboardHeight(lastKeyboardHeight: lastKeyboardHeight))
                .onAppear { onStickerKeyboardAppear?() }
                .onChange(of: stickerKeyboardUIState, initial: true) { _, state in
                    Self.reportStickerKeyboardError(state, to: onError)
                }
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier("cometchat.composer.stickerKeyboard")
                .transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
        }
    }

    // MARK: Storybook

    /// The composer with its sticker keyboard already open — how the storybook and the
    /// snapshot tests render state 37, which Compose keeps in local state (MC:553).
    /// Package-only: an integrator opens it with the sticker button.
    ///
    /// - Parameter lastKeyboardHeight: the software keyboard height to size it from, as if
    ///   one had shown; `nil` keeps Compose's starting 296.
    package func showingStickerKeyboard(lastKeyboardHeight: CGFloat? = nil) -> Self {
        var copy = self
        copy.stickerKeyboardOpenState = State(initialValue: true)
        if let lastKeyboardHeight { copy.lastKeyboardHeightState = State(initialValue: lastKeyboardHeight) }
        return copy
    }
}

// MARK: - Hiding the software keyboard

/// Compose's `keyboardController?.hide()` (MC:1632-1635). A zero-size view in the
/// composer's background gives it the composer's window, whose editing it ends — the
/// text view resigns, so the keyboard goes; the view itself stays (plan D2).
@MainActor
final class ComposerKeyboardDismisser {
    fileprivate weak var view: UIView?

    /// Ends editing in the composer's window. Nothing happens off-screen.
    func dismiss() {
        view?.window?.endEditing(true)
    }

    /// The anchor that tells the dismisser where the composer is.
    struct Anchor: UIViewRepresentable {
        let dismisser: ComposerKeyboardDismisser

        func makeUIView(context: Context) -> UIView {
            let view = UIView(frame: .zero)
            view.isUserInteractionEnabled = false
            view.isAccessibilityElement = false
            dismisser.view = view
            return view
        }

        func updateUIView(_ uiView: UIView, context: Context) {
            dismisser.view = uiView
        }
    }
}

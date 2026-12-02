import SwiftUI
import UIKit

// The `.singleLine` composer's floating shapes in SwiftUI (ENG-57383). The metrics and the
// surface rule are `ComposerSingleLineLayout.swift`'s; UIKit draws the same shapes from its own
// copy (`CometChatUIKit/MessageComposer/ComposerShapes.swift`).

/// A shape's outline: a circle or capsule when the surface has no corner and the shape is at its
/// resting height, else a continuous rounded rectangle — never more than half the height round.
/// A taller unset shape keeps ``ComposerMetrics/fullyRoundRadius``, circular until two continuous
/// corners fit on a side (ENG-57917).
package struct ComposerSurfaceShape: InsettableShape {
    /// How far along each side a continuous corner reaches, in multiples of its radius — Apple's
    /// continuous curve, `RoundedRectangle(style: .continuous)` and `CALayerCornerCurve.continuous`.
    package static let continuousCornerReach: CGFloat = 1.528665

    package var cornerRadius: CGFloat?
    var inset: CGFloat = 0

    package init(cornerRadius: CGFloat?) { self.cornerRadius = cornerRadius }

    package func path(in rect: CGRect) -> Path {
        let r = rect.insetBy(dx: inset, dy: inset)
        // Fully round is a true circle or capsule: a continuous corner as large as half the
        // height leaves straight slivers at the sides' midpoints.
        let corner = (cornerRadius ?? ComposerMetrics.fullyRoundRadius) - inset
        guard corner < r.height / 2 else { return Capsule(style: .circular).path(in: r) }
        // Grown past its resting height but short of ~61 pt, a fully round shape's two continuous
        // 20-pt corners overlap on a side, and the outline was drawn with the side's straight part
        // a pixel beside their curves. A circular corner of the same radius fits there and
        // carries the capsule on. A set corner stays continuous, as asked.
        let fits = 2 * corner * Self.continuousCornerReach <= min(r.width, r.height)
        let style: RoundedCornerStyle = cornerRadius == nil && !fits ? .circular : .continuous
        return RoundedRectangle(cornerRadius: max(corner, 0), style: style).path(in: r)
    }

    package func inset(by amount: CGFloat) -> ComposerSurfaceShape {
        var copy = self
        copy.inset += amount
        return copy
    }
}

/// Draws a surface behind its content: Liquid Glass, or the solid fill, then the outline.
struct ComposerSurfaceBackground: ViewModifier {
    let surface: ComposerSurface<Color>
    /// Glass that answers touches — the shapes that are buttons.
    let isInteractive: Bool

    func body(content: Content) -> some View {
        let shape = ComposerSurfaceShape(cornerRadius: surface.cornerRadius)
        glass(content, shape)
            .overlay {
                if surface.strokeWidth > 0 {
                    shape.strokeBorder(surface.strokeColor, lineWidth: surface.strokeWidth)
                }
            }
    }

    @ViewBuilder
    private func glass(_ content: Content, _ shape: ComposerSurfaceShape) -> some View {
        if surface.isGlass, #available(iOS 26.0, *) {
            content.glassEffect(.regular.interactive(isInteractive), in: shape)
        } else {
            content.background(shape.fill(surface.fill ?? .clear))
        }
    }
}

extension View {
    /// Draws a `.singleLine` shape's surface behind the view.
    func composerSurface(_ surface: ComposerSurface<Color>, interactive: Bool = false) -> some View {
        modifier(ComposerSurfaceBackground(surface: surface, isInteractive: interactive))
    }

    /// A tap target of at least 44 pt around a smaller shape, without taking more room in the row.
    func composerHitTarget(_ size: CGFloat) -> some View {
        let outset = ComposerMetrics.hitOutset(for: size)
        return padding(outset).contentShape(Rectangle()).padding(-outset)
    }
}

/// A glyph in a `.singleLine` shape: drawn into a 20-pt box, tinted.
struct ComposerShapeGlyph: View {
    let image: Image
    let tint: Color

    var body: some View {
        image
            .resizable()
            .scaledToFit()
            .foregroundStyle(tint)
            .frame(width: ComposerMetrics.glyphSize, height: ComposerMetrics.glyphSize)
    }
}

// MARK: - The shapes

/// The `+` circle — the attachment button, in a 40-pt circle.
struct ComposerAttachmentCircle: View {
    let style: ResolvedComposerStyle
    let isExpanded: Bool
    let onClick: () -> Void
    @Environment(\.displayScale) private var displayScale

    var body: some View {
        Button(action: onClick) {
            ComposerShapeGlyph(image: style.shapeAttachmentIcon, tint: style.attachmentIconTint)
                .frame(width: ComposerMetrics.circleSize, height: ComposerMetrics.circleSize)
                .composerSurface(style.surface(.attachment, displayScale: displayScale), interactive: true)
                .composerHitTarget(ComposerMetrics.circleSize)
        }
        .buttonStyle(UndimmedButtonStyle())
        .accessibilityLabel(isExpanded ? CometChatStrings.composerCloseAttachments
                                       : CometChatStrings.composerOpenAttachments)
        .accessibilityIdentifier("cometchat.composer.attachment")
    }
}

/// The sticker button, inside the input capsule at its trailing edge (ENG-57720): a 40-pt
/// square tap target with a 20-pt glyph, drawn on the capsule's own surface — it has none of its
/// own. `hideStickersButton` removes it and the text takes the capsule's trailing inset back.
struct ComposerStickerButton: View {
    let style: ResolvedComposerStyle
    let isStickerKeyboardOpen: Bool
    let onClick: () -> Void

    var body: some View {
        let active = resolveStickerVisualState(isStickerKeyboardOpen) == .active
        Button(action: onClick) {
            ComposerShapeGlyph(image: active ? style.stickerActiveIcon : style.stickerIcon,
                               tint: active ? style.stickerActiveIconTint : style.stickerIconTint)
                .frame(width: ComposerMetrics.stickerButtonSize, height: ComposerMetrics.stickerButtonSize)
                .composerHitTarget(ComposerMetrics.stickerButtonSize)
        }
        .buttonStyle(UndimmedButtonStyle())
        .accessibilityLabel(isStickerKeyboardOpen ? CometChatStrings.composerCloseStickers
                                                  : CometChatStrings.composerOpenStickers)
        .accessibilityIdentifier("cometchat.composer.sticker")
    }
}

/// The mic circle — the voice-recording button, in a 40-pt circle of its own (ENG-57720).
struct ComposerMicCircle: View {
    let style: ResolvedComposerStyle
    let onClick: () -> Void
    @Environment(\.displayScale) private var displayScale

    var body: some View {
        Button(action: onClick) {
            ComposerShapeGlyph(image: style.voiceRecordingIcon, tint: style.voiceRecordingIconTint)
                .frame(width: ComposerMetrics.circleSize, height: ComposerMetrics.circleSize)
                .composerSurface(style.surface(.mic, displayScale: displayScale), interactive: true)
                .composerHitTarget(ComposerMetrics.circleSize)
        }
        .buttonStyle(UndimmedButtonStyle())
        .accessibilityLabel(CometChatStrings.composerRecordVoiceMessage)
        .accessibilityIdentifier("cometchat.composer.mic")
    }
}

/// The send circle, always shown — v5's send button (ENG-57720): the `cc-send` glyph in white
/// on a solid circle, `sendButtonActiveBackgroundColor` with something to send and
/// `sendButtonInactiveBackgroundColor` without, never glass; or stop while an agent generates,
/// which takes no tap. Agent chat keeps its fixed arrow, on the shapes' surface while inactive.
/// A `sendButtonView` is drawn bare at its own width instead.
struct ComposerSendCircle<Content: View>: View {
    let style: ResolvedComposerStyle
    let isActive: Bool
    let isAIGenerating: Bool
    let isAgentChat: Bool
    let onClick: () -> Void
    /// `sendButtonView`'s content, which replaces the glyph; `nil` draws the default.
    let content: Content?
    @Environment(\.displayScale) private var displayScale

    var body: some View {
        let a = SendButtonAppearance(isActive: isActive, isAIGenerating: isAIGenerating, isAgentChat: isAgentChat)
        let state = ComposerSingleLineRules.sendState(isActive: isActive, isAIGenerating: isAIGenerating)
        let surface = Self.surface(state, isAgentChat: isAgentChat, style: style, displayScale: displayScale)
        Group {
            if let content {
                // Only the default button is the 40-pt circle (Ashfaq, 2026-11-18): a custom
                // `sendButtonView` keeps its own width — at least the circle's — 40 high, drawn
                // bare, with the same 44-pt hit target.
                content
                    .fixedSize(horizontal: true, vertical: false)
                    .frame(minWidth: ComposerMetrics.circleSize)
                    .frame(height: ComposerMetrics.circleSize)
                    .composerHitTarget(ComposerMetrics.circleSize)
            } else {
                Button {
                    if a.isClickable { onClick() }
                } label: {
                    glyph(a, state)
                        .frame(width: ComposerMetrics.circleSize, height: ComposerMetrics.circleSize)
                        .composerSurface(surface)
                        .composerHitTarget(ComposerMetrics.circleSize)
                }
                .buttonStyle(UndimmedButtonStyle())
                .disabled(!a.isClickable)
                .accessibilityLabel(Self.label(a.description))
                .accessibilityIdentifier("cometchat.composer.send")
            }
        }
    }

    /// The circle's surface in a state: the solid inactive or active circle — in agent chat the
    /// shapes' surface while inactive and the agent's fill while active, unless the integrator
    /// set the send button's. The stop keeps the primary fill in agent chat too: the white stop
    /// square on the agent's `neutral900` vanished in dark mode, where that token is white.
    static func surface(_ state: ComposerSingleLineRules.SendState, isAgentChat: Bool,
                        style: ResolvedComposerStyle, displayScale: CGFloat) -> ComposerSurface<Color> {
        switch state {
        case .inactive:
            return style.surface(isAgentChat ? .agentSendInactive : .sendInactive, displayScale: displayScale)
        case .active:
            var s = style.surface(.sendActive, displayScale: displayScale)
            if isAgentChat { s.fill = style.agentSendActiveBackgroundColor }
            return s
        case .stop:
            return style.surface(.sendActive, displayScale: displayScale)
        }
    }

    @ViewBuilder
    private func glyph(_ a: SendButtonAppearance, _ state: ComposerSingleLineRules.SendState) -> some View {
        switch a.icon {
        case .stop:
            // The stop square fills the circle as before; the asset carries its own margin.
            style.sendButtonStopIcon
                .resizable()
                .scaledToFit()
                .foregroundStyle(style.sendButtonIconTint)
                .frame(width: ComposerMetrics.circleSize, height: ComposerMetrics.circleSize)
        case .agentArrow:
            ComposerShapeGlyph(image: style.agentSendIcon,
                               tint: state == .inactive ? style.agentSendInactiveIconTint : style.agentSendIconTint)
        case .send:
            ComposerShapeGlyph(image: state == .inactive ? style.shapeSendInactiveIcon : style.shapeSendActiveIcon,
                               tint: style.shapeSendIconTint)
        }
    }

    static func label(_ d: SendButtonAppearance.Description) -> String {
        switch d {
        case .generating: CometChatStrings.composerAIGenerating
        case .send: CometChatStrings.composerSendMessage
        case .disabled: CometChatStrings.composerSendDisabled
        }
    }
}

// MARK: - Chrome the shapes draw instead

private struct ComposerShapeChromeKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    /// Inside a `.singleLine` shape: the toolbar and the default previews skip their own fill,
    /// outline, corner and margins — the shape around them draws its surface instead.
    package var composerShapeChrome: Bool {
        get { self[ComposerShapeChromeKey.self] }
        set { self[ComposerShapeChromeKey.self] = newValue }
    }
}

// MARK: - The keyboard's animation

/// The software keyboard's animation, read off its frame notifications — the toolbar moves on
/// it so it slides in step with the keyboard (ENG-57383 §3). Before the first notification it
/// is the keyboard's usual 0.25 s on its own curve.
struct ComposerKeyboardAnimation: Equatable, Sendable {
    var duration: Double = 0.25
    /// `UIView.AnimationCurve`'s raw value; the keyboard's is 7, which has no public case.
    var curve: Int = 7

    init() {}

    init(duration: Double, curve: Int) {
        self.duration = duration; self.curve = curve
    }

    /// From a keyboard notification's `userInfo`; `nil` when it carries no duration.
    init?(_ userInfo: [AnyHashable: Any]?) {
        guard let duration = (userInfo?[UIResponder.keyboardAnimationDurationUserInfoKey] as? NSNumber)?.doubleValue
        else { return nil }
        self.duration = duration
        curve = (userInfo?[UIResponder.keyboardAnimationCurveUserInfoKey] as? NSNumber)?.intValue ?? 7
    }

    /// The same duration and curve in SwiftUI. UIKit's four named curves map to theirs; the
    /// keyboard's own curve 7, which SwiftUI has no name for, takes the cubic Bézier closest to it. A zero duration — a
    /// hardware keyboard, or no animation — changes at once.
    var animation: Animation? {
        guard duration > 0 else { return nil }
        switch curve {
        case UIView.AnimationCurve.easeInOut.rawValue: return .easeInOut(duration: duration)
        case UIView.AnimationCurve.easeIn.rawValue: return .easeIn(duration: duration)
        case UIView.AnimationCurve.easeOut.rawValue: return .easeOut(duration: duration)
        case UIView.AnimationCurve.linear.rawValue: return .linear(duration: duration)
        default: return .timingCurve(0.38, 0.7, 0.125, 1, duration: duration)
        }
    }
}

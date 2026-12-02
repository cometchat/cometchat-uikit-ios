import UIKit
import CometChatCore

// The `.singleLine` composer's iOS-standard look in UIKit (ENG-57383, Ashfaq 2026-11-17):
//
//   [ reply / edit preview card            ]
//   [ attachment tray                      ]
//   [ + ][ —— text input —— 🙂 ][ 🎤 ][ ➤ ]
//   [ —— rich-text toolbar (on focus) ——  ]
//
// No bar behind the shapes and no separator above them: each shape is its own surface, Liquid
// Glass on iOS 26 and the theme's solid fill in a hairline outline on iOS 18–25 and under Reduce
// Transparency (`GlassRendering` decides, once, in `applyStyle`). The sticker button sits inside
// the input capsule, at its trailing edge, and the mic has a circle of its own — a pill while the
// AI button shows beside it (ENG-57724). The send circle is v5's: solid `primary` with something
// to send, solid `neutral300` without, never glass. `.multiLine` keeps its own look and reads none
// of this.
//
// The SwiftUI toolkit draws the same shapes from its own copy of these values
// (`CometChatUI/…/MessageComposer/Style/ComposerSingleLineLayout.swift`) — the toolkits never
// import each other. The appearance spec's `messageComposer` rows hold both to the same numbers.

/// The `.singleLine` composer's default sizes, in points — the spec's (ENG-57383 §3).
enum ComposerShapeMetrics {
    /// Between the screen's edge and the outermost shapes.
    static let sideMargin: CGFloat = 12
    /// Between two shapes in a row, and above and below the composer's shapes.
    static let shapeSpacing: CGFloat = 8
    /// The `+` circle, the mic circle and the send circle; each button in the mic circle.
    static let circleSize: CGFloat = 40
    /// A glyph inside a shape.
    static let glyphSize: CGFloat = 20
    /// The text input capsule's height with one line of text.
    static let inputMinHeight: CGFloat = 40
    /// "Fully round": the corner of a shape at its resting 40 pt. A taller shape keeps it.
    static let fullyRoundRadius: CGFloat = inputMinHeight / 2
    /// The text's inset from the input capsule's leading edge.
    static let inputLeadingInset: CGFloat = 14
    /// The text's inset from the input capsule's trailing edge when the capsule holds no sticker
    /// button.
    static let inputTrailingInset: CGFloat = 14
    /// Between the text and the sticker button inside the input capsule (ENG-57724).
    static let inputStickerSpacing: CGFloat = 4
    /// The sticker button inside the input capsule: a square, flush with the capsule's trailing
    /// edge, its glyph ``glyphSize``.
    static let stickerButtonSize: CGFloat = 40
    /// The rich-text toolbar capsule's height.
    static let toolbarHeight: CGFloat = 40
    /// Between the input row and the toolbar below it.
    static let toolbarTopSpacing: CGFloat = 8
    /// Between the preview and tray cards and the input row below them.
    static let cardBottomSpacing: CGFloat = 8
    /// The preview and tray cards' corner radius.
    static let cardCornerRadius: CGFloat = 16
    /// The smallest tap target any shape's button has, whatever it draws.
    static let minimumHitTarget: CGFloat = 44

    /// How far along each side a continuous corner reaches, in multiples of its radius — Apple's
    /// continuous curve, `CALayerCornerCurve.continuous` and SwiftUI's `RoundedRectangle(style: .continuous)`.
    static let continuousCornerReach: CGFloat = 1.528665

    /// A hairline at a screen scale — the fallback path's outline.
    static func hairline(scale: CGFloat) -> CGFloat { 1 / max(scale, 1) }

    /// The curve of a `radius` corner on a shape of `size`, as SwiftUI's: circular for a circle or
    /// capsule (half the height); for a fully round shape grown past its resting height, circular
    /// too until two continuous corners fit on a side (~61 pt) — overlapping, their border was
    /// drawn with the side's straight part a pixel beside the curves (ENG-57917). Continuous
    /// otherwise, a set corner always.
    static func cornerCurve(radius: CGFloat, size: CGSize, isFullyRound: Bool) -> CALayerCornerCurve {
        guard radius < size.height / 2 else { return .circular }
        let fits = 2 * radius * continuousCornerReach <= min(size.width, size.height)
        return isFullyRound && !fits ? .circular : .continuous
    }

    /// How far a `size`-pt button's tap target reaches past its edge on each side, so it is at
    /// least ``minimumHitTarget``.
    static func hitOutset(for size: CGFloat) -> CGFloat { max(0, (minimumHitTarget - size) / 2) }
}

/// The floating shapes of the `.singleLine` composer.
enum ComposerShapeKind: CaseIterable {
    /// The `+` circle.
    case attachment
    /// The text input capsule, the sticker button inside it.
    case input
    /// The mic circle — a pill while the AI button shows before the mic (or the
    /// `auxillaryButtonView` in it).
    case pill
    /// The send circle with nothing to send: a solid circle, never glass (v5's disabled send).
    case sendInactive
    /// The send circle with something to send, and while an AI reply generates (stop).
    case sendActive
    /// Agent chat's send circle with nothing to send: the shapes' surface, as before ENG-57724.
    case agentSendInactive
    /// The rich-text toolbar capsule.
    case toolbar
    /// The reply and edit preview cards.
    case card
}

/// How one shape is drawn: glass, or a solid fill, with an optional outline and corner.
struct ComposerShapeSurface: Equatable {
    /// Liquid Glass. `fill` is `nil` then.
    var isGlass: Bool
    /// The solid fill, when not glass.
    var fill: UIColor?
    /// The outline's colour; drawn only when `strokeWidth` is above 0.
    var strokeColor: UIColor
    var strokeWidth: CGFloat
    /// `nil` is fully round — a circle or a capsule.
    var cornerRadius: CGFloat?

    /// The radius for a shape `height` tall: the corner, else fully round — half the height up
    /// to ``ComposerShapeMetrics/fullyRoundRadius``, so a grown input is a rounded rectangle, not an oval.
    func radius(height: CGFloat) -> CGFloat {
        min(cornerRadius ?? ComposerShapeMetrics.fullyRoundRadius, height / 2)
    }

    /// No surface at all — a shape `.multiLine` does not draw.
    static let none = ComposerShapeSurface(isGlass: false, fill: nil, strokeColor: .clear, strokeWidth: 0,
                                           cornerRadius: 0)
}

/// What a style says about the shapes. Only values the integrator **set** are given; `nil`
/// takes the default — the same rule as SwiftUI's `ComposerSurfaceStyle`.
struct ComposerShapeStyle {
    /// Every shape's fill (`backgroundColor`). Set, it replaces glass — the header's rule.
    var backgroundColor: UIColor?
    /// Every shape's outline (`borderColor`).
    var strokeColor: UIColor?
    /// Every shape's outline width (`borderWidth`).
    var strokeWidth: CGFloat?
    /// Every shape's corner (`cornerRadius`); unset is fully round.
    var cornerRadius: CGFloat?
    /// The toolbar's border (`composerSeparatorColor`). Ahead of `borderColor` for the toolbar;
    /// not drawn on glass, as before.
    var separatorColor: UIColor?
    /// Per-shape overrides, ahead of the values above for that shape only.
    var overrides: [ComposerShapeKind: Override]

    struct Override: Equatable {
        var fill: UIColor?
        var strokeColor: UIColor?
        var strokeWidth: CGFloat?
        var cornerRadius: CGFloat?
    }

    /// The theme's defaults.
    struct Defaults {
        /// A shape's fill on the fallback path.
        var fill: UIColor
        /// A shape's hairline on the fallback path.
        var stroke: UIColor
        /// The toolbar's border on the fallback path (the separator's default).
        var toolbarStroke: UIColor
        /// The active send circle's fill.
        var activeSendFill: UIColor
        /// The inactive send circle's fill.
        var inactiveSendFill: UIColor
        /// The hairline's width at this screen's scale.
        var hairline: CGFloat
    }

    /// One shape's surface.
    ///
    /// - Fill: the shape's override, else `backgroundColor`; either one set replaces glass. The
    ///   send circles take only their own override, else `activeSendFill` / `inactiveSendFill`,
    ///   and are never glass. With nothing set the shape is glass on the material path, else the
    ///   theme's fill.
    /// - Outline: the shape's override, else `borderColor` / `borderWidth`; for the toolbar
    ///   `composerSeparatorColor` comes first, off glass. With nothing set: none on glass or on the
    ///   send circles, a hairline otherwise.
    /// - Corner: the shape's override, else `cornerRadius`, else fully round — the cards 16 pt.
    func surface(_ shape: ComposerShapeKind, isMaterial: Bool, defaults: Defaults) -> ComposerShapeSurface {
        let o = overrides[shape] ?? Override()
        let fill: UIColor?
        let isGlass: Bool
        if shape == .sendActive {
            fill = o.fill ?? defaults.activeSendFill
            isGlass = false
        } else if shape == .sendInactive {
            fill = o.fill ?? defaults.inactiveSendFill
            isGlass = false
        } else if let set = o.fill ?? backgroundColor {
            fill = set
            isGlass = false
        } else {
            isGlass = isMaterial
            fill = isMaterial ? nil : defaults.fill
        }
        let defaultWidth: CGFloat = (isGlass || shape.isSolidSend) ? 0 : defaults.hairline
        let width = o.strokeWidth ?? strokeWidth ?? defaultWidth
        let color: UIColor
        if shape == .toolbar {
            color = (isGlass ? nil : separatorColor) ?? o.strokeColor ?? strokeColor ?? defaults.toolbarStroke
        } else {
            color = o.strokeColor ?? strokeColor ?? defaults.stroke
        }
        let radius = o.cornerRadius ?? cornerRadius ?? (shape == .card ? ComposerShapeMetrics.cardCornerRadius : nil)
        return ComposerShapeSurface(isGlass: isGlass, fill: fill, strokeColor: color, strokeWidth: width,
                                    cornerRadius: radius)
    }
}

extension ComposerShapeKind {
    /// The send circles drawn solid on every path — v5's send button (ENG-57724).
    var isSolidSend: Bool { self == .sendActive || self == .sendInactive }
}

/// What the `.singleLine` composer shows — the same rules as SwiftUI's `ComposerSingleLineRules`.
enum ComposerShapeRules {

    /// The rich-text toolbar shows below the input while the text input has focus — only with
    /// the toolbar on (`showRichTextFormattingOptions`), a format enabled and outside agent chat.
    /// Recording and the sticker keyboard take focus away, so it hides then too; it stays up
    /// while the link dialog it opened is on screen.
    static func showsToolbar(toolbarEnabled: Bool, hasEnabledFormats: Bool, isAgentChat: Bool,
                             isInputFocused: Bool, isRecording: Bool, isStickerKeyboardOpen: Bool,
                             isLinkEditorOpen: Bool) -> Bool {
        guard toolbarEnabled, hasEnabledFormats, !isAgentChat else { return false }
        guard !isRecording, !isStickerKeyboardOpen else { return false }
        return isInputFocused || isLinkEditorOpen
    }

    /// The send circle's three states.
    enum SendState: Equatable {
        /// Nothing to send: `inactiveSendButtonBackgroundColor`, a solid circle (agent chat: the
        /// shapes' surface).
        case inactive
        /// Text or a staged attachment: `activeSendButtonBackgroundColor`, a solid circle.
        case active
        /// An AI reply is generating: `sendButtonStopIcon` on the active circle.
        case stop
    }

    static func sendState(isActive: Bool, isAIGenerating: Bool) -> SendState {
        isAIGenerating ? .stop : (isActive ? .active : .inactive)
    }

    /// Agent chat's inactive arrow tint: the integrator's, else the button tint on a fill they
    /// chose, else the secondary icon tint the other shapes' glyphs take.
    static func inactiveSendGlyphTint(explicit: UIColor?, hasCustomFill: Bool, onCustomFill: UIColor,
                                      onShape: UIColor) -> UIColor {
        explicit ?? (hasCustomFill ? onCustomFill : onShape)
    }
}

// MARK: - The shape view

/// A `.singleLine` shape: Liquid Glass or the solid fill, the outline and the corner, drawn behind
/// the one content view it holds. Its tap area reaches ``hitOutset`` past its edges, so a 40-pt
/// shape still takes a 44-pt touch.
final class ComposerShapeView: UIView {
    /// The view drawn on the surface.
    let content: UIView
    /// The glass, behind the content and never taking a touch.
    let glass = UIVisualEffectView(effect: nil)
    /// Glass that answers touches — the shapes that are buttons.
    var isInteractiveGlass = false
    /// How far touches reach past the shape's edge.
    var hitOutset: CGFloat = 0
    private var contentConstraints: [NSLayoutConstraint] = []

    /// The surface; `nil` draws nothing — the `.multiLine` layout and the custom secondary slot.
    var surface: ComposerShapeSurface? {
        didSet { applySurface() }
    }

    /// The content's inset from the shape's edges.
    var contentInsets: NSDirectionalEdgeInsets = .zero {
        didSet {
            guard contentInsets != oldValue else { return }
            contentConstraints[0].constant = contentInsets.top
            contentConstraints[1].constant = contentInsets.leading
            contentConstraints[2].constant = -contentInsets.trailing
            contentConstraints[3].constant = -contentInsets.bottom
        }
    }

    init(content: UIView, identifier: String) {
        self.content = content
        super.init(frame: .zero)
        accessibilityIdentifier = identifier
        translatesAutoresizingMaskIntoConstraints = false
        glass.translatesAutoresizingMaskIntoConstraints = false
        glass.isUserInteractionEnabled = false
        glass.isHidden = true
        glass.clipsToBounds = true
        addSubview(glass)
        content.translatesAutoresizingMaskIntoConstraints = false
        addSubview(content)
        contentConstraints = [
            content.topAnchor.constraint(equalTo: topAnchor),
            content.leadingAnchor.constraint(equalTo: leadingAnchor),
            content.trailingAnchor.constraint(equalTo: trailingAnchor),
            content.bottomAnchor.constraint(equalTo: bottomAnchor),
        ]
        NSLayoutConstraint.activate(contentConstraints + [
            glass.topAnchor.constraint(equalTo: topAnchor),
            glass.leadingAnchor.constraint(equalTo: leadingAnchor),
            glass.trailingAnchor.constraint(equalTo: trailingAnchor),
            glass.bottomAnchor.constraint(equalTo: bottomAnchor),
        ])
        registerForTraitChanges([UITraitUserInterfaceStyle.self]) { (self: Self, _: UITraitCollection) in
            self.applySurface()
        }
    }

    required init?(coder: NSCoder) { fatalError("built in code") }

    /// The corner the surface asks for at the current height.
    var resolvedCornerRadius: CGFloat {
        guard let surface else { return 0 }
        return surface.radius(height: bounds.height)
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        applyCorner()
    }

    override func point(inside point: CGPoint, with event: UIEvent?) -> Bool {
        bounds.insetBy(dx: -hitOutset, dy: -hitOutset).contains(point)
    }

    /// The touch reaches the content even in the outset band around the shape.
    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        guard !isHidden, alpha > 0.01, isUserInteractionEnabled, self.point(inside: point, with: event) else {
            return nil
        }
        let hit = super.hitTest(point, with: event)
        guard hit === self, !content.frame.contains(point), !content.isHidden else { return hit }
        // In the outset band: the nearest point of the content takes it.
        let clamped = CGPoint(x: min(max(point.x, content.frame.minX), content.frame.maxX - 0.5),
                              y: min(max(point.y, content.frame.minY), content.frame.maxY - 0.5))
        return content.hitTest(convert(clamped, to: content), with: event) ?? self
    }

    private func applySurface() {
        guard let surface else {
            glass.effect = nil
            glass.isHidden = true
            backgroundColor = .clear
            layer.borderWidth = 0
            layer.cornerRadius = 0
            return
        }
        if surface.isGlass, #available(iOS 26.0, *) {
            let effect = UIGlassEffect(style: .regular)
            effect.isInteractive = isInteractiveGlass
            glass.effect = effect
            glass.isHidden = false
            backgroundColor = .clear
        } else {
            glass.effect = nil
            glass.isHidden = true
            backgroundColor = surface.fill ?? .clear
        }
        layer.borderWidth = surface.strokeWidth
        layer.borderColor = surface.strokeColor.resolvedColor(with: traitCollection).cgColor
        applyCorner()
    }

    private func applyCorner() {
        let radius = resolvedCornerRadius
        let curve = ComposerShapeMetrics.cornerCurve(radius: radius, size: bounds.size,
                                                     isFullyRound: surface?.cornerRadius == nil)
        layer.cornerRadius = radius
        layer.cornerCurve = curve
        glass.layer.cornerRadius = radius
        glass.layer.cornerCurve = curve
    }
}

// MARK: - The input capsule's content

/// The input capsule's content (ENG-57724): the text view, then the sticker button flush with the
/// capsule's trailing edge, bottom-aligned so the button stays by the last line as the text grows.
/// The button's tap target reaches ``buttonHitOutset`` past its frame on every side — into the gap
/// before the text and above it — so the 40-pt button takes a 44-pt touch inside the capsule too;
/// past the capsule's own edges the shape's ``ComposerShapeView/hitOutset`` brings it the rest.
final class ComposerInputContentStack: UIStackView {
    /// The button whose touch area reaches past its frame: the sticker button.
    weak var outsetButton: UIView?
    /// How far that touch area reaches.
    var buttonHitOutset: CGFloat = 0

    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        if !isHidden, alpha > 0.01, isUserInteractionEnabled, let button = outsetButton, button.superview === self,
           !button.isHidden, button.alpha > 0.01, button.isUserInteractionEnabled,
           !button.frame.contains(point),
           button.frame.insetBy(dx: -buttonHitOutset, dy: -buttonHitOutset).contains(point) {
            // In the band round the button: its nearest point takes it.
            let clamped = CGPoint(x: min(max(point.x, button.frame.minX), button.frame.maxX - 0.5),
                                  y: min(max(point.y, button.frame.minY), button.frame.maxY - 0.5))
            return button.hitTest(convert(clamped, to: button), with: event)
        }
        return super.hitTest(point, with: event)
    }
}

// MARK: - The keyboard's animation

/// The software keyboard's animation, read off its frame notifications — the `.singleLine` toolbar
/// moves on it, so it slides in step with the keyboard (ENG-57383 §3). Before the first
/// notification it is the keyboard's usual 0.25 s on its own curve, 7.
struct ComposerKeyboardAnimation: Equatable {
    var duration: TimeInterval = 0.25
    /// `UIView.AnimationCurve`'s raw value; the keyboard's is 7, which has no public case.
    var curve: Int = 7

    init() {}

    init(duration: TimeInterval, curve: Int) {
        self.duration = duration; self.curve = curve
    }

    /// From a keyboard notification's `userInfo`; `nil` when it carries no duration.
    init?(_ userInfo: [AnyHashable: Any]?) {
        guard let duration = (userInfo?[UIResponder.keyboardAnimationDurationUserInfoKey] as? NSNumber)?.doubleValue
        else { return nil }
        self.duration = duration
        curve = (userInfo?[UIResponder.keyboardAnimationCurveUserInfoKey] as? NSNumber)?.intValue ?? 7
    }

    /// The keyboard's own curve as animation options — UIKit takes any curve, the private 7
    /// included, shifted into the options' curve bits.
    var options: UIView.AnimationOptions {
        UIView.AnimationOptions(rawValue: UInt(max(curve, 0)) << 16)
    }
}

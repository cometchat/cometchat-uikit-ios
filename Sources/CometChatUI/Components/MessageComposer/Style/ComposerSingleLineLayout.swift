import CoreGraphics

// The `.singleLine` composer's iOS-standard look in SwiftUI (ENG-57383, Ashfaq 2026-11-17): the
// metrics, the rule that resolves each floating shape's surface from the style, and the rules
// that decide what shows. The toolkits never import each other, so UIKit keeps its own copy of
// the same values and rules (`CometChatUIKit/MessageComposer/ComposerShapes.swift`); the
// appearance spec's §4.27 rows hold the two to the same numbers.
//
//   [ reply / edit preview card            ]
//   [ attachment tray                      ]
//   [ + ][ —— text input —— 🙂 ][ 🎤 ][ ➤ ]
//   [ —— rich-text toolbar (on focus) ——  ]
//
// There is no bar behind the shapes and no separator above them: each shape is its own surface,
// Liquid Glass on iOS 26 and the theme's solid fill in a hairline outline on iOS 18–25 and under
// Reduce Transparency (`GlassRendering` decides, as everywhere). The sticker button sits inside
// the input capsule, at its trailing edge (ENG-57720). The send circle is v5's: solid `primary`
// with something to send, solid `neutral300` without, never glass. `.multiLine` keeps its own
// look and does not read any of this.

/// The `.singleLine` composer's default sizes, in points — the spec's (ENG-57383 §3).
package enum ComposerMetrics {
    /// Between the screen's edge and the outermost shapes.
    package static let sideMargin: CGFloat = 12
    /// Between two shapes in a row, and above and below the composer's shapes.
    package static let shapeSpacing: CGFloat = 8
    /// The `+` circle, the mic circle and the send circle.
    package static let circleSize: CGFloat = 40
    /// A glyph inside a shape.
    package static let glyphSize: CGFloat = 20
    /// The text input capsule's height with one line of text.
    package static let inputMinHeight: CGFloat = 40
    /// The text's inset from the input capsule's leading edge.
    package static let inputLeadingInset: CGFloat = 14
    /// The text's inset from the input capsule's trailing edge when the capsule holds no sticker
    /// button.
    package static let inputTrailingInset: CGFloat = 14
    /// Between the text and the sticker button inside the input capsule (ENG-57720).
    package static let inputStickerSpacing: CGFloat = 4
    /// The sticker button inside the input capsule: a square tap target, flush with the
    /// capsule's trailing edge, its glyph ``glyphSize``.
    package static let stickerButtonSize: CGFloat = 40
    /// The rich-text toolbar capsule's height.
    package static let toolbarHeight: CGFloat = 40
    /// Between the input row and the toolbar below it.
    package static let toolbarTopSpacing: CGFloat = 8
    /// Between the preview and tray cards and the input row below them.
    package static let cardBottomSpacing: CGFloat = 8
    /// "Fully round": the corner of a shape at its resting 40 pt. A shape that grows taller — the
    /// input with more lines, or at a large text size — keeps this corner rather than turning
    /// into an oval.
    package static let fullyRoundRadius: CGFloat = inputMinHeight / 2
    /// The preview and tray cards' corner radius.
    package static let cardCornerRadius: CGFloat = 16
    /// The smallest tap target any shape's button has, whatever it draws.
    package static let minimumHitTarget: CGFloat = 44

    /// A hairline at a screen scale — the fallback path's outline.
    package static func hairline(scale: CGFloat) -> CGFloat { 1 / max(scale, 1) }

    /// How far a `size`-pt button's tap target reaches past its edge on each side, so it is at
    /// least ``minimumHitTarget``.
    package static func hitOutset(for size: CGFloat) -> CGFloat { max(0, (minimumHitTarget - size) / 2) }
}

/// The floating shapes of the `.singleLine` composer.
package enum ComposerShape: CaseIterable, Sendable {
    /// The `+` circle (or the `secondaryButtonView` in it).
    case attachment
    /// The text input capsule, the sticker button inside it.
    case input
    /// The mic circle (or the `auxiliaryButtonView` in it).
    case mic
    /// The send circle with nothing to send: a solid circle, never glass (v5's disabled send).
    case sendInactive
    /// The send circle with something to send, and while an agent generates (stop).
    case sendActive
    /// Agent chat's send circle with nothing to send: the shapes' surface, as before ENG-57720.
    case agentSendInactive
    /// The rich-text toolbar capsule.
    case toolbar
    /// The reply and edit preview cards, and the attachment tray's card.
    case card
}

/// How one shape is drawn: glass, or a solid fill, with an optional outline and corner.
package struct ComposerSurface<Paint: Equatable>: Equatable {
    /// Liquid Glass. `fill` is `nil` then.
    package var isGlass: Bool
    /// The solid fill, when not glass.
    package var fill: Paint?
    /// The outline's colour; drawn only when `strokeWidth` is above 0.
    package var strokeColor: Paint
    package var strokeWidth: CGFloat
    /// `nil` is fully round — a circle or a capsule.
    package var cornerRadius: CGFloat?

    package init(isGlass: Bool, fill: Paint?, strokeColor: Paint, strokeWidth: CGFloat, cornerRadius: CGFloat?) {
        self.isGlass = isGlass; self.fill = fill
        self.strokeColor = strokeColor; self.strokeWidth = strokeWidth; self.cornerRadius = cornerRadius
    }

    /// The radius for a shape `height` tall: the corner, else fully round — half the height up
    /// to ``ComposerMetrics/fullyRoundRadius``, so a grown input is a rounded rectangle, not an oval.
    package func radius(height: CGFloat) -> CGFloat {
        min(cornerRadius ?? ComposerMetrics.fullyRoundRadius, height / 2)
    }
}

/// What a style says about the shapes, in the toolkit's own paint (`Color` or `UIColor`). Only
/// values the integrator **set** are given; `nil` takes the default.
package struct ComposerSurfaceStyle<Paint: Equatable> {
    /// Every shape's fill (`backgroundColor`). Set, it replaces glass — the header's rule.
    package var backgroundColor: Paint?
    /// Every shape's outline (`strokeColor` / UIKit `borderColor`).
    package var strokeColor: Paint?
    /// Every shape's outline width (`strokeWidth` / UIKit `borderWidth`).
    package var strokeWidth: CGFloat?
    /// Every shape's corner (`cornerRadius`); unset is fully round.
    package var cornerRadius: CGFloat?
    /// The toolbar's border (`separatorColor` / UIKit `composerSeparatorColor`). Ahead of
    /// `strokeColor` for the toolbar; not drawn on glass, as before.
    package var separatorColor: Paint?
    /// Per-shape overrides, ahead of the values above for that shape only.
    package var overrides: [ComposerShape: Override]

    package struct Override: Equatable {
        package var fill: Paint?
        package var strokeColor: Paint?
        package var strokeWidth: CGFloat?
        package var cornerRadius: CGFloat?

        package init(fill: Paint? = nil, strokeColor: Paint? = nil, strokeWidth: CGFloat? = nil,
                     cornerRadius: CGFloat? = nil) {
            self.fill = fill; self.strokeColor = strokeColor
            self.strokeWidth = strokeWidth; self.cornerRadius = cornerRadius
        }
    }

    package init(backgroundColor: Paint? = nil, strokeColor: Paint? = nil, strokeWidth: CGFloat? = nil,
                 cornerRadius: CGFloat? = nil, separatorColor: Paint? = nil,
                 overrides: [ComposerShape: Override] = [:]) {
        self.backgroundColor = backgroundColor; self.strokeColor = strokeColor
        self.strokeWidth = strokeWidth; self.cornerRadius = cornerRadius
        self.separatorColor = separatorColor; self.overrides = overrides
    }

    /// The theme's defaults, in the same paint.
    package struct Defaults {
        /// A shape's fill on the fallback path.
        package var fill: Paint
        /// A shape's hairline on the fallback path.
        package var stroke: Paint
        /// The toolbar's border on the fallback path (the separator's default).
        package var toolbarStroke: Paint
        /// The active send circle's fill.
        package var activeSendFill: Paint
        /// The inactive send circle's fill.
        package var inactiveSendFill: Paint
        /// The hairline's width at this screen's scale.
        package var hairline: CGFloat

        package init(fill: Paint, stroke: Paint, toolbarStroke: Paint, activeSendFill: Paint,
                     inactiveSendFill: Paint, hairline: CGFloat) {
            self.fill = fill; self.stroke = stroke; self.toolbarStroke = toolbarStroke
            self.activeSendFill = activeSendFill; self.inactiveSendFill = inactiveSendFill
            self.hairline = hairline
        }
    }

    /// One shape's surface.
    ///
    /// - Fill: the shape's override, else `backgroundColor`; either one set replaces glass. The
    ///   send circles take only their own override, else `activeSendFill` / `inactiveSendFill`,
    ///   and are never glass. With nothing set the shape is glass on the material path, else the
    ///   theme's fill.
    /// - Outline: the shape's override, else `strokeColor` / `strokeWidth`; for the toolbar
    ///   `separatorColor` comes first, off glass. With nothing set: none on glass or on the
    ///   send circles, a hairline otherwise.
    /// - Corner: the shape's override, else `cornerRadius`, else fully round — the cards 16 pt.
    package func surface(_ shape: ComposerShape, isMaterial: Bool, defaults: Defaults) -> ComposerSurface<Paint> {
        let o = overrides[shape] ?? Override()
        let fill: Paint?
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
        let color: Paint
        if shape == .toolbar {
            color = (isGlass ? nil : separatorColor) ?? o.strokeColor ?? strokeColor ?? defaults.toolbarStroke
        } else {
            color = o.strokeColor ?? strokeColor ?? defaults.stroke
        }
        let radius = o.cornerRadius ?? cornerRadius ?? (shape == .card ? ComposerMetrics.cardCornerRadius : nil)
        return ComposerSurface(isGlass: isGlass, fill: fill, strokeColor: color, strokeWidth: width,
                               cornerRadius: radius)
    }
}

/// What the `.singleLine` composer shows, as values both toolkits read.
package enum ComposerSingleLineRules {

    /// The rich-text toolbar shows below the input while the text input has focus — only with
    /// `enableRichTextFormatting` on, a format enabled and outside agent chat. Recording and the
    /// sticker keyboard take focus away, so it hides then too; it stays up while the link
    /// dialog it opened is on screen.
    package static func showsToolbar(enableRichTextFormatting: Bool, hasEnabledFormats: Bool, isAgentChat: Bool,
                                     isInputFocused: Bool, isRecording: Bool, isStickerKeyboardOpen: Bool,
                                     isLinkEditorOpen: Bool = false) -> Bool {
        guard enableRichTextFormatting, hasEnabledFormats, !isAgentChat else { return false }
        guard !isRecording, !isStickerKeyboardOpen else { return false }
        return isInputFocused || isLinkEditorOpen
    }

    /// The mic stays visible while typing (Ashfaq, 2026-11-17); only its hide flag removes it.
    package static func micIsVisible(hideVoiceRecordingButton: Bool) -> Bool { !hideVoiceRecordingButton }

    /// The send circle's three states.
    package enum SendState: Equatable, Sendable {
        /// Nothing to send: `sendButtonInactive…`, the shape's surface.
        case inactive
        /// Text or a staged attachment: `sendButtonActive…`, a solid circle.
        case active
        /// An agent is generating: `sendButtonStopIcon` on the active circle.
        case stop
    }

    package static func sendState(isActive: Bool, isAIGenerating: Bool) -> SendState {
        isAIGenerating ? .stop : (isActive ? .active : .inactive)
    }

    /// Agent chat's inactive send glyph's tint: the integrator's, else the button tint on a fill
    /// they chose, else the secondary icon tint the other shapes' glyphs take.
    package static func inactiveSendGlyphTint<Paint>(explicit: Paint?, hasCustomFill: Bool,
                                                     onCustomFill: Paint, onShape: Paint) -> Paint {
        explicit ?? (hasCustomFill ? onCustomFill : onShape)
    }
}

extension ComposerShape {
    /// The send circles drawn solid on every path — v5's send button (ENG-57720).
    var isSolidSend: Bool { self == .sendActive || self == .sendInactive }
}

extension ComposerSurface: Sendable where Paint: Sendable {}
extension ComposerSurfaceStyle: Sendable where Paint: Sendable {}
extension ComposerSurfaceStyle.Override: Sendable where Paint: Sendable {}
extension ComposerSurfaceStyle.Defaults: Sendable where Paint: Sendable {}

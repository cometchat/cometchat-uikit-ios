import UIKit
import CometChatSDK
import CometChatCore

// The list's AI panels (plan §2.3; states 32-34): the conversation starter, the smart replies and the
// conversation summary. Behaviour is the Kotlin toolkit's (`…kotlin…/CometChatMessageList.kt:1182-1310`):
// each panel attaches on Loading / Loaded, the starter and smart replies detach on a tap, which emits
// `ComposeMessage`; the smart replies' close clears them; the summary's close dismisses it. What the
// store fetches is shared. The look is v5's (`CometChatAIConversationStarter.swift`,
// `CometChatAISmartReply.swift`, `CometChatAIConversationSummary.swift`), measured as the pure list
// measures it (`MessageListAI.swift`), and overridable per panel through the list's
// `conversationStarterStyle` / `smartRepliesStyle` / `conversationSummaryStyle`, as Kotlin's
// `setAIConversationStarterStyle` and friends do (`:2202-2367`) — but, unlike Kotlin, a style set that
// way outranks the list style and is never clobbered (``aiPanelStyle(_:)``; android-bugs.md L246).
//
// **Not Kotlin's placement:** Kotlin attaches every panel to the list's footer container after
// `removeAllViews()`, so enabling an AI feature destroys the integrator's footer. The panels here take a
// region of their own above the footer, so the footer slot survives every AI flag (surface.md §4;
// tests.md §3).

/// One panel's look with every default decided — v5's per-panel styles over the theme.
@MainActor
struct ResolvedAIPanelStyle {
    var panelBackground: UIColor?
    var panelBorderColor: UIColor
    var panelBorderWidth: CGFloat
    var panelCornerRadius: CGFloat
    var titleFont: UIFont
    var titleColor: UIColor
    var closeImage: UIImage
    var closeTint: UIColor
    var rowFont: UIFont
    var rowColor: UIColor
    var rowBackground: UIColor
    var rowBorderColor: UIColor
    var rowBorderWidth: CGFloat
    var rowCornerRadius: CGFloat
    var errorFont: UIFont
    var errorColor: UIColor
    /// Whether the panel's own surface is Liquid Glass. The panels float over the rows (appearance
    /// spec §6.3 row 16), so the surface is chrome and follows Core's one gate
    /// (`GlassRendering.isMaterial`: the `.glass` path, iOS 26+, Reduce Transparency off) — the
    /// same gate the pure toolkit's `AIPanelChrome` reads, so the two agree.
    ///
    /// Glass replaces a fill; it never adds a surface. The starter has no container at all —
    /// `panelBackground` is nil here and `.clear` in v5
    /// (`CometChatAIConversationStarter.swift:72`, `:86`) — so it is never material and draws the
    /// same nothing on both paths.
    var panelIsMaterial: Bool = false

    /// v5's defaults: the starter sits on nothing and its chips are 15-corner pills with no stroke; the
    /// other two sit on `background1` (r4 for the replies, r2 for the summary) and their rows take a
    /// 1 pt `strokeLight` at r2. Error copy is Body regular `textSecondary` throughout.
    init(kind: MessageListAIPanel.Kind, theme t: CometChatUIKitTheme,
         starter: AIConversationStarterStyle? = nil, replies: AISmartRepliesStyle? = nil,
         summary: AIConversationSummaryStyle? = nil,
         reduceTransparency: Bool = UIAccessibility.isReduceTransparencyEnabled) {
        let xmark = UIImage(systemName: "xmark") ?? UIImage()
        switch kind {
        case .starter:
            // v5's starter has no container of its own: its style is the chip's, so these stay bare.
            panelBackground = nil
            panelBorderColor = .clear
            panelBorderWidth = 0
            panelCornerRadius = 0
            titleFont = t.heading4Medium
            titleColor = t.textPrimary
            closeImage = xmark
            closeTint = t.iconTintPrimary
            rowFont = starter?.textFont ?? t.bodyRegular
            rowColor = starter?.textColor ?? t.textPrimary
            rowBackground = starter?.backgroundColor ?? t.background1
            rowBorderColor = starter?.borderColor ?? t.strokeLight
            rowBorderWidth = (starter?.borderWidth ?? -1) >= 0 ? starter!.borderWidth : 0
            rowCornerRadius = (starter?.cornerRadius ?? -1) >= 0 ? starter!.cornerRadius : 15
            errorFont = starter?.errorViewTextFont ?? t.bodyRegular
            errorColor = starter?.errorViewTextColor ?? t.textSecondary
        case .smartReplies:
            panelBackground = replies?.backgroundColor ?? t.background1
            panelBorderColor = replies?.borderColor ?? .clear
            panelBorderWidth = (replies?.borderWidth ?? -1) >= 0 ? replies!.borderWidth : 0
            panelCornerRadius = (replies?.cornerRadius ?? -1) >= 0 ? replies!.cornerRadius : 16   // r4
            titleFont = replies?.titleTextFont ?? t.heading4Medium
            titleColor = replies?.titleTextColor ?? t.textPrimary
            closeImage = replies?.cancelButtonImage ?? xmark
            closeTint = replies?.cancelButtonImageTintColor ?? t.iconTintPrimary
            rowFont = replies?.repliesTextFont ?? t.bodyRegular
            rowColor = replies?.repliesTextColor ?? t.textPrimary
            rowBackground = replies?.repliesViewBackgroundColor ?? t.background1
            rowBorderColor = replies?.repliesViewBorderColor ?? t.strokeLight
            rowBorderWidth = (replies?.repliesViewBorderWidth ?? -1) >= 0 ? replies!.repliesViewBorderWidth : 1
            rowCornerRadius = (replies?.repliesViewCornerRadius ?? -1) >= 0 ? replies!.repliesViewCornerRadius : 8
            errorFont = replies?.errorViewTextFont ?? t.bodyRegular
            errorColor = replies?.errorViewTextColor ?? t.textSecondary
        case .summary:
            panelBackground = summary?.backgroundColor ?? t.background1
            panelBorderColor = summary?.borderColor ?? .clear
            panelBorderWidth = (summary?.borderWidth ?? -1) >= 0 ? summary!.borderWidth : 0
            panelCornerRadius = (summary?.cornerRadius ?? -1) >= 0 ? summary!.cornerRadius : 8     // r2
            titleFont = summary?.titleTextFont ?? t.heading4Medium
            titleColor = summary?.titleTextColor ?? t.textPrimary
            closeImage = summary?.cancelButtonImage ?? xmark
            closeTint = summary?.cancelButtonImageTintColor ?? t.iconTintPrimary
            rowFont = summary?.summaryTextFont ?? t.bodyRegular
            rowColor = summary?.summaryTextColor ?? t.textPrimary
            rowBackground = t.background1
            rowBorderColor = t.strokeLight
            rowBorderWidth = 0
            rowCornerRadius = 8
            errorFont = summary?.errorViewTextFont ?? t.bodyRegular
            errorColor = summary?.errorViewTextColor ?? t.textSecondary
        }
        panelIsMaterial = panelBackground != nil
            && GlassRendering.isMaterial(renderPath: t.renderPath, reduceTransparency: reduceTransparency)
    }
}

/// One AI panel: a title with a close button (smart replies, summary), then rows or text.
@MainActor
final class MessageListAIPanel: UIView {
    enum Kind { case starter, smartReplies, summary }

    let kind: Kind
    let titleLabel = UILabel()
    /// v5's `UIButton(type: .system)`, sized by its image, with a tap target of at least 44 × 44
    /// centred on the glyph (ENG-57480). The glyph and the header's layout are unchanged.
    let closeButton: UIButton = HitAreaButton(type: .system)
    let body = UIStackView()
    /// The panel's Liquid Glass, behind the content and hidden on every other path.
    let glassView = UIVisualEffectView()
    /// Whether the panel's surface is Liquid Glass right now. For tests.
    var isMaterial: Bool { !glassView.isHidden }
    var onSelect: ((String) -> Void)?
    var onClose: (() -> Void)?
    /// The look now on screen; ``apply(_:)`` replaces it and redraws what the body holds.
    private(set) var look: ResolvedAIPanelStyle
    /// What the body is showing, so a restyle can redraw it without the store.
    private enum Content: Equatable { case none, loading, error, rows([String]), text(String) }
    private var content: Content = .none
    private let theme: CometChatUIKitTheme

    init(kind: Kind, theme t: CometChatUIKitTheme, look: ResolvedAIPanelStyle? = nil) {
        self.kind = kind
        self.theme = t
        self.look = look ?? ResolvedAIPanelStyle(kind: kind, theme: t)
        super.init(frame: .zero)
        let header = UIStackView(arrangedSubviews: [titleLabel, closeButton])
        header.alignment = .center
        header.isHidden = kind == .starter
        closeButton.setContentHuggingPriority(.required, for: .horizontal)
        closeButton.addAction(UIAction { [weak self] _ in self?.onClose?() }, for: .touchUpInside)
        titleLabel.text = kind == .summary ? CometChatStrings.conversationSummary : CometChatStrings.smartReplies
        body.axis = .vertical
        body.spacing = 8
        body.alignment = kind == .starter ? .leading : .fill
        let stack = UIStackView(arrangedSubviews: [header, body])
        stack.axis = .vertical
        stack.spacing = 8
        let insets = kind == .summary ? UIEdgeInsets(top: 8, left: 16, bottom: 8, right: 16)
                                      : UIEdgeInsets(top: 8, left: 8, bottom: 8, right: 8)
        cometChatEmbed(stack, insets: insets)
        // The panel's Liquid Glass, behind everything and hidden on every other path; kept rather
        // than rebuilt per restyle, as the composer's container does
        // (`CometChatMessageComposer+Layout.swift:272-280`).
        glassView.translatesAutoresizingMaskIntoConstraints = false
        glassView.isUserInteractionEnabled = false
        glassView.isHidden = true
        insertSubview(glassView, at: 0)
        NSLayoutConstraint.activate([
            glassView.leadingAnchor.constraint(equalTo: leadingAnchor),
            glassView.trailingAnchor.constraint(equalTo: trailingAnchor),
            glassView.topAnchor.constraint(equalTo: topAnchor),
            glassView.bottomAnchor.constraint(equalTo: bottomAnchor),
        ])
        // v5: the starter sits on nothing; the other two on `background1` with a black 10 % shadow.
        if kind != .starter {
            layer.shadowColor = t.composerConstant(.messageListAIPanelShadow).resolvedColor(with: traitCollection).cgColor
            layer.shadowOpacity = 1
            layer.shadowRadius = 10
            layer.shadowOffset = CGSize(width: 1, height: 1)
        }
        accessibilityIdentifier = {
            switch kind {
            case .starter: "cometchat.messageList.ai.starter"
            case .smartReplies: "cometchat.messageList.ai.smartReplies"
            case .summary: "cometchat.messageList.ai.summary"
            }
        }()
        applyChrome()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    // MARK: - The ✕'s tap target (ENG-57480)

    /// The ✕'s 44-pt square reaches past the header, and a little past the panel's own edge, so the
    /// panel takes a point in it even where its subviews' bounds would not, and hands it to the ✕ —
    /// as the SwiftUI panel raises its header over the content.
    override func point(inside point: CGPoint, with event: UIEvent?) -> Bool {
        super.point(inside: point, with: event) || closeTargetContains(point, event)
    }

    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        guard let hit = super.hitTest(point, with: event) else { return nil }
        return closeTargetContains(point, event) ? closeButton : hit
    }

    /// Whether `point` (in the panel's space) falls in the ✕'s tap target while it can be tapped.
    private func closeTargetContains(_ point: CGPoint, _ event: UIEvent?) -> Bool {
        guard kind != .starter, !closeButton.isHidden, closeButton.isEnabled,
              closeButton.isUserInteractionEnabled else { return false }
        return closeButton.point(inside: convert(point, to: closeButton), with: event)
    }

    /// Kotlin's `aiXView?.setStyle(style)` (`:2204`, `:2342`, and `applyStyle` `:880-887`): the panel
    /// takes the new look at once, body included.
    func apply(_ look: ResolvedAIPanelStyle) {
        self.look = look
        applyChrome()
        redraw()
    }

    private func applyChrome() {
        layer.cornerRadius = look.panelCornerRadius
        // Master plan §4 ("Theming — narrow by construction"): glass may be tinted, never given a
        // border or a shadow — the material carries its own edge and depth. Both are the opaque
        // path's, as v5 draws them; the radius is the same on both, the shape the material is cut
        // to. `MessageListAIPanel`'s own `shadowPath` is unset, so clearing the opacity is enough.
        if look.panelIsMaterial, #available(iOS 26.0, *) {
            glassView.effect = UIGlassEffect(style: .regular)
            glassView.isHidden = false
            glassView.layer.cornerRadius = look.panelCornerRadius
            glassView.clipsToBounds = true
            backgroundColor = .clear
            layer.borderWidth = 0
            layer.borderColor = UIColor.clear.cgColor
            layer.shadowOpacity = 0
        } else {
            glassView.effect = nil
            glassView.isHidden = true
            backgroundColor = look.panelBackground
            layer.borderWidth = look.panelBorderWidth
            layer.borderColor = look.panelBorderColor.resolvedColor(with: traitCollection).cgColor
            layer.shadowOpacity = kind == .starter ? 0 : 1
        }
        titleLabel.font = look.titleFont
        titleLabel.textColor = look.titleColor
        closeButton.setImage(look.closeImage, for: .normal)
        closeButton.tintColor = look.closeTint
    }

    private func redraw() {
        switch content {
        case .none: break
        case .loading: showLoading(theme)
        case .error: showError(theme)
        case .rows(let rows): showRows(rows, theme)
        case .text(let text): showText(text, theme)
        }
    }

    func showLoading(_ t: CometChatUIKitTheme) {
        content = .loading
        body.arrangedSubviews.forEach { $0.removeFromSuperview() }
        for width in [180, 140, 200] as [CGFloat] {
            let bar = UIView()
            bar.backgroundColor = t.background4
            bar.layer.cornerRadius = 8
            bar.widthAnchor.constraint(equalToConstant: width).isActive = true
            bar.heightAnchor.constraint(equalToConstant: 32).isActive = true
            body.addArrangedSubview(bar)
        }
    }

    func showError(_ t: CometChatUIKitTheme) {
        content = .error
        body.arrangedSubviews.forEach { $0.removeFromSuperview() }
        let label = UILabel()
        label.text = CometChatStrings.somethingWentWrong
        label.font = look.errorFont
        label.textColor = look.errorColor
        label.textAlignment = .center
        body.addArrangedSubview(label)
    }

    func showRows(_ rows: [String], _ t: CometChatUIKitTheme) {
        content = .rows(rows)
        body.arrangedSubviews.forEach { $0.removeFromSuperview() }
        for text in rows {
            let button = UIButton(type: .system)
            var config = UIButton.Configuration.plain()
            config.title = text
            config.baseForegroundColor = look.rowColor
            config.contentInsets = NSDirectionalEdgeInsets(top: 8, leading: 12, bottom: 8, trailing: 12)
            let font = look.rowFont
            config.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { attributes in
                var a = attributes
                a.font = font
                return a
            }
            button.configuration = config
            button.contentHorizontalAlignment = .leading
            button.backgroundColor = look.rowBackground
            // The starter's chips are v5's 15-corner pills; the smart replies' rows r2 with a 1 pt stroke.
            button.layer.cornerRadius = look.rowCornerRadius
            button.layer.borderWidth = look.rowBorderWidth
            button.layer.borderColor = look.rowBorderColor.resolvedColor(with: traitCollection).cgColor
            button.addAction(UIAction { [weak self] _ in self?.onSelect?(text) }, for: .touchUpInside)
            button.accessibilityIdentifier = "cometchat.messageList.ai.row"
            body.addArrangedSubview(button)
        }
    }

    func showText(_ text: String, _ t: CometChatUIKitTheme) {
        content = .text(text)
        body.arrangedSubviews.forEach { $0.removeFromSuperview() }
        let label = UILabel()
        label.text = text
        label.numberOfLines = 0
        label.font = look.rowFont
        label.textColor = look.rowColor
        body.addArrangedSubview(label)
    }
}

extension CometChatMessageList {

    /// The panel shown, if any — the summary outranks the starter, which outranks the smart replies,
    /// as Kotlin's single footer holds the last one attached.
    func renderAIPanels() {
        let t = theme
        var panel: MessageListAIPanel?
        switch store.conversationSummaryUIState {
        case .idle: break
        case .loading:
            panel = aiPanel(.summary)
            panel?.showLoading(t)
        case .loaded(let summary):
            panel = aiPanel(.summary)
            panel?.showText(summary, t)
        case .error:
            panel = aiPanel(.summary)
            panel?.showError(t)
        }
        if panel == nil {
            switch store.conversationStarterUIState {
            case .idle: break
            case .loading:
                panel = aiPanel(.starter)
                panel?.showLoading(t)
            case .loaded(let starters):
                panel = aiPanel(.starter)
                panel?.showRows(starters, t)
            case .error:
                panel = aiPanel(.starter)
                panel?.showError(t)
            }
        }
        if panel == nil {
            switch store.smartRepliesUIState {
            case .idle: break
            case .loading:
                panel = aiPanel(.smartReplies)
                panel?.showLoading(t)
            case .loaded(let replies):
                panel = aiPanel(.smartReplies)
                panel?.showRows(replies, t)
            case .error:
                panel = aiPanel(.smartReplies)
                panel?.showError(t)
            }
        }
        aiPanelContainer.arrangedSubviews.forEach { if $0 !== panel { $0.removeFromSuperview() } }
        if let panel, panel.superview == nil { aiPanelContainer.addArrangedSubview(panel) }
        aiPanelContainer.isHidden = panel == nil
    }

    /// The look a panel of `kind` wears now, resolved fresh on every call.
    ///
    /// **Precedence** (android-bugs.md L246, owner's decision 2026-10-01 — a deliberate deviation from
    /// Kotlin's `applyStyle`, which clobbers the dedicated setter at `:879-887`):
    /// 1. the dedicated setter — ``CometChatMessageList/conversationStarterStyle`` and its two siblings;
    /// 2. else the list style's matching field — `style.aiConversationStarterStyle` and siblings;
    /// 3. else the panel's own v5 default, decided inside ``ResolvedAIPanelStyle``.
    ///
    /// The override is the property's own non-`nil`-ness: nothing shadows it, so no later ``setupStyle()``
    /// can overwrite it, and setting it to `nil` is the deliberate clear that hands the panel back to the
    /// list style. v5 behaves this way already — a panel's `static style` is read in the panel's own
    /// `setupStyle()` and `MessageListStyle` has no AI fields (`CometChatAIConversationStarter.swift:35`,
    /// `:85`; `CometChatAISmartReply.swift:49`, `:113`; `CometChatAIConversationSummary.swift:51`, `:107`;
    /// `MessageListStyle.swift:10-68` at origin/master-v5).
    func aiPanelStyle(_ kind: MessageListAIPanel.Kind) -> ResolvedAIPanelStyle {
        ResolvedAIPanelStyle(kind: kind, theme: theme,
                             starter: conversationStarterStyle ?? style.aiConversationStarterStyle,
                             replies: smartRepliesStyle ?? style.aiSmartRepliesStyle,
                             summary: conversationSummaryStyle ?? style.aiConversationSummaryStyle)
    }

    /// Pushes the resolved styles into every panel on screen — Kotlin's `aiXView?.setStyle(…)`, which
    /// reaches a view that already exists and nothing else. A panel made later resolves the same way in
    /// ``aiPanel(_:)``, so the precedence holds whatever the order of the calls.
    func restyleAIPanels() {
        for panel in aiPanelContainer.arrangedSubviews.compactMap({ $0 as? MessageListAIPanel }) {
            panel.apply(aiPanelStyle(panel.kind))
        }
    }

    private func aiPanel(_ kind: MessageListAIPanel.Kind) -> MessageListAIPanel {
        if let existing = aiPanelContainer.arrangedSubviews.first(where: { ($0 as? MessageListAIPanel)?.kind == kind })
            as? MessageListAIPanel {
            return existing
        }
        let panel = MessageListAIPanel(kind: kind, theme: theme, look: aiPanelStyle(kind))
        let id = user?.uid ?? group?.guid ?? ""
        switch kind {
        case .starter:
            panel.onSelect = { [weak self] text in
                CometChatEvents.emitUIEvent(.composeMessage(id: id, text: text))
                self?.store.clearConversationStarter()
            }
        case .smartReplies:
            panel.onSelect = { [weak self] text in
                CometChatEvents.emitUIEvent(.composeMessage(id: id, text: text))
                self?.store.clearSmartReplies()
            }
            panel.onClose = { [weak self] in self?.store.clearSmartReplies() }
        case .summary:
            panel.onClose = { [weak self] in self?.store.dismissConversationSummary() }
        }
        return panel
    }
}

import UIKit
import CometChatSDK
import CometChatCore

/// The long-press menu — v5's `MessagePopupViewController` (`Custom ContextMenu/
/// MessagePopupViewController.swift:147-482` at origin/master-v5) with the Kotlin popup's behaviour
/// (`CometChatMessagePopupMenu.kt:173-684` at ff3d94b42): the bubble redrawn over a dimmed page, the
/// quick reactions above it and the option card below it on the bubble's side, pushed back inside
/// 80 pt from the top and 40 pt from the bottom. The options come split by Core's
/// `MessageOptionsPaginator.split`, as the SwiftUI menu's do: the first six, then a "More" row that
/// expands the rest in place, inside the same card, and as that group's header collapses them again
/// (ENG-57994, Ashfaq 2026-11-25 — plan D11's pages reversed; there is no "Back"). "More" only
/// navigates: it never closes the menu and never reaches the list (CometChatUIKit.md §4.1). The
/// card is as wide as its widest row in either state.
///
/// Liquid Glass (phase 1, approved): the option card, the quick-reactions bar and the add-reaction
/// button are `UIGlassEffect` where Core's one rule says so — `GlassRendering.isMaterial`, the same
/// gate the SwiftUI menu reads. Below iOS 26, on the `.fallback` path and under Reduce Transparency
/// every surface keeps v5's opaque fill and the 1-pt hairline round the bar. Radii, metrics and
/// motion are the same on both paths.
///
/// Apple Messages on iOS 26 (ENG-57989 R1, ENG-57992): the page behind is a flat dim — black at
/// 40% in light, 60% in dark — not a blur; the card is 26 pt continuous and the bar a capsule; the
/// pressed row's bubble is hidden while its copy is up; and the menu comes and goes with
/// ``MessagePopupTransition``'s springs, not a cross-dissolve.
@MainActor
final class MessagePopupViewController: UIViewController {

    /// v5's values (`MessagePopupViewController.swift`, `CometChatMessageOption.swift:16-21`,
    /// `QuickReactionsStyle.swift`) — the SwiftUI menu's measurements.
    enum Metrics {
        static let cardMinWidth: CGFloat = 250
        static let rowHeight: CGFloat = 44
        static let rowInset: CGFloat = 16            // p4
        static let iconSize: CGFloat = 20
        /// The "More" row's chevron, after its glyph, and the gap before it (ENG-57994): the
        /// symbol at 12 pt semibold in a 12-pt box — the SwiftUI row draws the same.
        static let chevronSize: CGFloat = 12
        static let rowSpacing: CGFloat = 8           // p2
        /// "More" expanding and collapsing: the SwiftUI card's spring.
        static let expansionDuration: TimeInterval = 0.35
        static let expansionBounce: CGFloat = 0.2
        static let reactionsHeight: CGFloat = 40
        static let addSize: CGFloat = 24
        /// The option card's corners, continuous (R4); the bar is a capsule.
        static let cardCornerRadius: CGFloat = 26
        static let addCornerRadius: CGFloat = 12           // r3
        static let minY: CGFloat = 80
        static let bottomInset: CGFloat = 40
        static let spacing: CGFloat = 10
    }

    let message: BaseMessage
    let options: [CometChatMessageOption]
    let quickReactions: [String]?
    /// The list's `addReactionIcon`, or `nil` for the Kit's own glyph — Kotlin's
    /// `popup.setAddReactionIcon(addReactionIcon)` with its `!= 0` fallback
    /// (`CometChatMessagePopupMenu.kt:175-176`, `:620`).
    let addReactionIcon: UIImage?
    let snapshot: UIView?
    let anchor: CGRect
    let alignment: MessageBubbleAlignment
    let theme: CometChatUIKitTheme
    var onOption: ((CometChatMessageOption) -> Void)?
    var onReaction: ((String) -> Void)?
    var onAddReaction: (() -> Void)?

    /// The page behind the menu: the dim, and the tap that closes the menu.
    let backdrop = UIView()
    let card = UIStackView()
    let cardContainer = UIView()
    /// The rows' scroll view, inside the card: the card is as tall as its rows up to the space the
    /// window leaves it, and scrolls past that, so every option stays reachable (ENG-41358).
    let cardScroll = UIScrollView()
    private var cardWidthConstraint: NSLayoutConstraint?
    let reactionsBar = UIStackView()
    /// The quick-reaction buttons, in the bar's order.
    private(set) var emojiButtons: [UIButton] = []
    private var barGlass: UIVisualEffectView?
    /// Where the bubble's copy sits in the menu, its lift aside.
    private(set) var copyFrame: CGRect = .zero
    /// The pressed row: its bubble is hidden while the copy stands in for it.
    weak var source: CometChatMessageBubble?
    /// The transition running, or the last one.
    private(set) var transition: MessagePopupTransition?
    /// Whether "More" has expanded the rest of the options.
    private(set) var isExpanded = false
    /// The "More" row's title: the Kit's own, which follows the app's language. A picture in
    /// another language hands its translated one, as it hands its options — the SwiftUI card's
    /// `moreOption`. Set before the view loads.
    var moreTitle = CometChatStrings.optionMore
    /// The options shown at once and the ones "More" expands — Core's split, the SwiftUI card's.
    private(set) lazy var split = MessageOptionsPaginator.split(options)
    /// The "More" row, which is also the expanded group's header. `nil` with six options or fewer.
    private(set) var moreRow: MessageMenuRow?
    /// The card's arranged subviews above "More" (the first rows and their hairlines) and below it.
    private var firstViews: [UIView] = []
    private var overflowViews: [UIView] = []

    /// Whether this menu's surfaces are Liquid Glass. Core's one rule and nothing else decides it:
    /// the `.glass` render path, iOS 26 or later, Reduce Transparency off. Read once, so the card,
    /// the bar and the add button cannot disagree. The backdrop does not read it: it dims on
    /// every path.
    private(set) lazy var isMaterial = GlassRendering.isMaterial(
        renderPath: theme.renderPath, reduceTransparency: UIAccessibility.isReduceTransparencyEnabled)

    /// The glass behind each surface, for tests: the card's, the bar's and the add button's.
    private(set) var glassViews: [UIVisualEffectView] = []

    /// The add-reaction button's own 24-pt r12 box — the button sits inside it, so the material
    /// can go behind the glyph where `UIButton`'s own subview order would not keep it.
    private(set) var addReactionSurface: UIView?

    /// Whether a given surface is Liquid Glass right now — the header bar's `chromeIsMaterial`
    /// for the three surfaces of this menu.
    func surfaceIsMaterial(_ surface: UIView) -> Bool {
        glassViews.contains { $0.superview === surface }
    }

    /// Puts a `UIGlassEffect` view behind `surface`'s content, clipped to `cornerRadius`, and
    /// clears the surface's own fill — the message header's `installChrome`
    /// (`CometChatMessageHeader.swift:663-681`) and the composer's rounded `glassView`
    /// (`CometChatMessageComposer+Layout.swift:272-285`), applied per surface.
    @discardableResult
    private func installGlass(behind surface: UIView, cornerRadius: CGFloat,
                              cornerCurve: CALayerCornerCurve = .circular) -> UIVisualEffectView? {
        guard isMaterial, #available(iOS 26.0, *) else { return nil }
        surface.backgroundColor = .clear
        let glass = UIVisualEffectView(effect: UIGlassEffect())
        glass.translatesAutoresizingMaskIntoConstraints = false
        glass.layer.cornerRadius = cornerRadius
        glass.layer.cornerCurve = cornerCurve
        glass.clipsToBounds = cornerRadius > 0
        surface.insertSubview(glass, at: 0)
        NSLayoutConstraint.activate([
            glass.leadingAnchor.constraint(equalTo: surface.leadingAnchor),
            glass.trailingAnchor.constraint(equalTo: surface.trailingAnchor),
            glass.topAnchor.constraint(equalTo: surface.topAnchor),
            glass.bottomAnchor.constraint(equalTo: surface.bottomAnchor),
        ])
        glassViews.append(glass)
        return glass
    }

    init(message: BaseMessage, options: [CometChatMessageOption], quickReactions: [String]?,
         addReactionIcon: UIImage? = nil, snapshot: UIView?,
         anchor: CGRect, alignment: MessageBubbleAlignment, theme: CometChatUIKitTheme) {
        self.message = message
        self.options = options
        self.quickReactions = quickReactions
        self.addReactionIcon = addReactionIcon
        self.snapshot = snapshot
        self.anchor = anchor
        self.alignment = alignment
        self.theme = theme
        super.init(nibName: nil, bundle: nil)
        modalPresentationStyle = .overFullScreen
        transitioningDelegate = self
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        // The page behind is dimmed, as Messages dims it on iOS 26 (ENG-57989 R1, R3; ENG-57992):
        // black at 40% in light and 60% in dark, on every path, following the appearance while
        // the menu is up. It replaces v5's `.systemUltraThinMaterial` blur, which ENG-40950
        // (Ashfaq 2026-10-29) had brought back over the clear layer of e3d781d10 so the lifted
        // bubble never drew beside a sharp copy of itself: the pressed row's bubble is now hidden
        // while its copy is up (``source``), so the dim alone is enough. On the glass path the
        // card, the bar and the add button stay Liquid Glass over it (R2).
        backdrop.backgroundColor = Self.dim
        backdrop.frame = view.bounds
        backdrop.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        backdrop.accessibilityIdentifier = "cometchat.messageMenu.background"
        view.addSubview(backdrop)
        let dismissTap = UITapGestureRecognizer(target: self, action: #selector(backgroundTapped))
        backdrop.addGestureRecognizer(dismissTap)
        view.accessibilityIdentifier = "cometchat.messageMenu"

        if let snapshot {
            snapshot.frame = anchor
            snapshot.isUserInteractionEnabled = false
            view.addSubview(snapshot)
        }
        buildReactions()
        buildCard()
        buildRows()
    }

    // MARK: - Quick reactions (v5 `CometChatQuickReactions.swift:70-148`)

    private func buildReactions() {
        guard let reactions = quickReactions else { return }
        reactionsBar.axis = .horizontal
        reactionsBar.spacing = 4                                                   // s1
        reactionsBar.alignment = .center
        reactionsBar.isLayoutMarginsRelativeArrangement = true
        reactionsBar.layoutMargins = UIEdgeInsets(top: 2, left: 12, bottom: 2, right: 12)   // p / p3
        reactionsBar.backgroundColor = theme.background1
        // A capsule (R4): half its height, set again on every layout.
        reactionsBar.layer.cornerRadius = Metrics.reactionsHeight / 2
        // Circular, as its glass: a layer's default curve is continuous, and two continuous corners
        // do not fit on a capsule's end — their border was drawn with the end's straight part on the
        // frame edge, beside the curve (ENG-58012; the composer's capsules, ENG-57917).
        reactionsBar.layer.cornerCurve = .circular
        // It grows out of, and shrinks into, its bottom corner on the bubble's side.
        reactionsBar.layer.anchorPoint = CGPoint(x: alignment == .right ? 1 : 0, y: 1)
        // v5's 1-pt hairline belongs to the opaque look; the material carries its own edge, as the
        // SwiftUI bar's glass branch drops the style's border.
        reactionsBar.layer.borderWidth = isMaterial ? 0 : 1
        reactionsBar.accessibilityIdentifier = "cometchat.messageMenu.reactions"
        barGlass = installGlass(behind: reactionsBar, cornerRadius: Metrics.reactionsHeight / 2)
        for emoji in reactions {
            let button = UIButton(type: .system)
            button.setTitle(emoji, for: .normal)
            button.titleLabel?.font = theme.heading2Regular
            button.accessibilityIdentifier = "cometchat.messageMenu.reaction.\(emoji)"
            button.addAction(UIAction { [weak self] _ in self?.reactionTapped(emoji) }, for: .touchUpInside)
            reactionsBar.addArrangedSubview(button)
            emojiButtons.append(button)
        }
        let add = UIButton(type: .system)
        add.setImage(addReactionIcon ?? CometChatAsset.addReaction.uiImage, for: .normal)
        add.tintColor = theme.iconTintSecondary
        // v5's `backgroundColor03` box; the glass path draws the material instead (on the host
        // below, never inside the button — `UIButton` re-orders its own subviews on every layout
        // and would push an effect view over the glyph).
        add.backgroundColor = isMaterial ? .clear : theme.background3
        add.layer.cornerRadius = Metrics.addCornerRadius
        add.accessibilityLabel = CometChatStrings.addReaction
        add.accessibilityIdentifier = "cometchat.messageMenu.addReaction"
        add.addAction(UIAction { [weak self] _ in self?.addTapped() }, for: .touchUpInside)
        let host = UIView()
        host.layer.cornerRadius = Metrics.addCornerRadius
        host.clipsToBounds = true
        host.accessibilityIdentifier = "cometchat.messageMenu.addReaction.surface"
        installGlass(behind: host, cornerRadius: Metrics.addCornerRadius)
        host.cometChatEmbed(add)
        host.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            host.widthAnchor.constraint(equalToConstant: Metrics.addSize),
            host.heightAnchor.constraint(equalToConstant: Metrics.addSize),
        ])
        addReactionSurface = host
        reactionsBar.addArrangedSubview(host)
        reactionsBar.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(reactionsBar)
        reactionsBar.heightAnchor.constraint(equalToConstant: Metrics.reactionsHeight).isActive = true
    }

    // MARK: - The card

    private func buildCard() {
        card.axis = .vertical
        card.spacing = 0
        cardContainer.backgroundColor = theme.background1
        cardContainer.layer.cornerRadius = Metrics.cardCornerRadius
        cardContainer.layer.cornerCurve = .continuous
        cardContainer.clipsToBounds = true
        installGlass(behind: cardContainer, cornerRadius: Metrics.cardCornerRadius, cornerCurve: .continuous)
        cardScroll.showsVerticalScrollIndicator = false
        // The card's frame already clears the edges, so the scroll view adds no safe-area inset.
        cardScroll.contentInsetAdjustmentBehavior = .never
        cardContainer.cometChatEmbed(cardScroll)
        card.translatesAutoresizingMaskIntoConstraints = false
        cardScroll.addSubview(card)
        NSLayoutConstraint.activate([
            card.topAnchor.constraint(equalTo: cardScroll.contentLayoutGuide.topAnchor),
            card.bottomAnchor.constraint(equalTo: cardScroll.contentLayoutGuide.bottomAnchor),
            card.leadingAnchor.constraint(equalTo: cardScroll.contentLayoutGuide.leadingAnchor),
            card.trailingAnchor.constraint(equalTo: cardScroll.contentLayoutGuide.trailingAnchor),
            card.widthAnchor.constraint(equalTo: cardScroll.frameLayoutGuide.widthAnchor),
        ])
        cardContainer.translatesAutoresizingMaskIntoConstraints = false
        cardContainer.accessibilityIdentifier = "cometchat.messageMenu.card"
        view.addSubview(cardContainer)
        let width = cardContainer.widthAnchor.constraint(equalToConstant: cardWidth)
        width.isActive = true
        cardWidthConstraint = width
    }

    /// The widest row in either state, "More" and its chevron included, at least 250 (Kotlin
    /// `measureWidestRowWidth`, `:540-581`), and no wider than the window less 16 a side.
    var cardWidth: CGFloat {
        func width(_ title: String) -> CGFloat {
            (title as NSString).size(withAttributes: [.font: theme.bodyRegular]).width
        }
        var widest = options.map { width($0.title) }.max() ?? 0
        if !split.overflow.isEmpty {
            widest = max(widest, width(moreTitle) + Metrics.rowSpacing + Metrics.chevronSize)
        }
        let row = widest + 2 * Metrics.rowInset + Metrics.iconSize + Metrics.rowSpacing
        return min(max(row.rounded(.up), Metrics.cardMinWidth), max(view.bounds.width - 32, 0))
    }

    /// Every row, once, in one stack: the first options, "More", the rest. Which of them show is
    /// ``isExpanded``'s business (``applyExpansion()``); nothing is rebuilt when it changes.
    private func buildRows() {
        for (index, option) in split.first.enumerated() {
            if index > 0 { firstViews.append(makeDivider()) }
            firstViews.append(makeRow(option, at: index))
        }
        if !split.overflow.isEmpty {
            firstViews.append(makeDivider())
            let more = CometChatMessageOption(id: MessageOptionID.more.rawValue, title: moreTitle,
                                              icon: UIImage(systemName: "ellipsis"))
            let row = MessageMenuRow(option: more, theme: theme, hasDisclosure: true)
            // One id for the element in both toolkits (ENG-57989 R9).
            row.accessibilityIdentifier = "cometchat.messageList.option.more"
            row.addAction(UIAction { [weak self] _ in self?.moreTapped() }, for: .touchUpInside)
            moreRow = row
            for (index, option) in split.overflow.enumerated() {
                overflowViews.append(makeDivider())
                overflowViews.append(makeRow(option, at: split.first.count + index))
            }
        }
        let header: [UIView] = moreRow.map { [$0] } ?? []
        (firstViews + header + overflowViews).forEach(card.addArrangedSubview)
        // The card opens folded: what "More" holds is built hidden.
        fold(overflowViews, away: true)
        view.setNeedsLayout()
    }

    private func makeRow(_ option: CometChatMessageOption, at index: Int) -> MessageMenuRow {
        let row = MessageMenuRow(option: option, theme: theme)
        row.addAction(UIAction { [weak self] _ in self?.optionTapped(index) }, for: .touchUpInside)
        return row
    }

    private func makeDivider() -> UIView {
        let divider = UIView()
        divider.backgroundColor = theme.composerConstant(.messageOptionDivider)
        divider.heightAnchor.constraint(equalToConstant: 1 / UIScreen.main.scale).isActive = true
        return divider
    }

    /// Expands the options past the first six under "More", or folds them away again. Animated, the
    /// rows fold and unfold and the card follows them on one spring; the card is the same view,
    /// and the same surface, throughout.
    func setExpanded(_ expanded: Bool, animated: Bool) {
        guard moreRow != nil, expanded != isExpanded else { return }
        isExpanded = expanded
        let apply = { [self] in
            applyExpansion()
            view.setNeedsLayout()
            view.layoutIfNeeded()
        }
        guard animated else { return apply() }
        UIView.animate(springDuration: Metrics.expansionDuration, bounce: Metrics.expansionBounce,
                       options: [.allowUserInteraction, .beginFromCurrentState], animations: apply)
    }

    /// The stack's arranged subviews after ``isExpanded`` changed: one group hidden and clear, the
    /// other shown, "More" still there with its chevron turned. Each group changes sides exactly
    /// once per call — a stack view counts the `isHidden` writes made inside an animation, so a
    /// view is never told twice.
    private func applyExpansion() {
        fold(firstViews, away: isExpanded)
        fold(overflowViews, away: !isExpanded)
        moreRow?.isDisclosed = isExpanded
        // The other group starts from its top.
        cardScroll.contentOffset = .zero
    }

    private func fold(_ views: [UIView], away: Bool) {
        for view in views {
            view.isHidden = away
            view.alpha = away ? 0 : 1
        }
    }

    /// The rows showing in the current state, top to bottom, for tests.
    var visibleRows: [MessageMenuRow] {
        let header: [UIView] = moreRow.map { [$0] } ?? []
        let shown = isExpanded ? header + overflowViews : firstViews + header
        return shown.compactMap { $0 as? MessageMenuRow }
    }

    /// Their option ids.
    var visibleRowIDs: [String] { visibleRows.map(\.option.id) }

    // MARK: - Placement (v5 `:280-482`)

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        let bounds = view.bounds
        // The card fits the window this menu covers, not the screen: an iPad window in Slide Over is
        // 320 wide on a screen three times that (WS-13 K4).
        let cardWidth = cardWidth
        if cardWidthConstraint?.constant != cardWidth { cardWidthConstraint?.constant = cardWidth }
        // The card is as tall as its rows, up to the space between 80 from the top and 40 from the
        // bottom; past that its rows scroll (ENG-41358).
        let rows = card.systemLayoutSizeFitting(CGSize(width: cardWidth, height: UIView.layoutFittingCompressedSize.height),
                                                withHorizontalFittingPriority: .required,
                                                verticalFittingPriority: .fittingSizeLevel)
        let room = max(bounds.height - Metrics.bottomInset - Metrics.minY, 0)
        let cardHeight = min(rows.height, room)
        let barHeight = quickReactions == nil ? 0 : Metrics.reactionsHeight
        let barWidth = quickReactions == nil ? 0 : reactionsBar.systemLayoutSizeFitting(UIView.layoutFittingCompressedSize).width
        // The stack: bar, bubble, card — shifted to fit between 80 from the top and 40 from the bottom.
        var top = anchor.minY - (barHeight > 0 ? barHeight + Metrics.spacing : 0)
        let total = (barHeight > 0 ? barHeight + Metrics.spacing : 0) + anchor.height + Metrics.spacing + cardHeight
        let maxTop = bounds.height - Metrics.bottomInset - total
        top = min(max(top, Metrics.minY), max(maxTop, Metrics.minY))
        let shift = top + (barHeight > 0 ? barHeight + Metrics.spacing : 0) - anchor.minY
        let bubble = anchor.offsetBy(dx: 0, dy: shift)
        copyFrame = bubble
        if let snapshot { place(snapshot, at: bubble) }
        func x(_ width: CGFloat) -> CGFloat {
            let raw = alignment == .right ? bubble.maxX - width : bubble.minX
            return min(max(raw, 16), bounds.width - 16 - width)
        }
        if barHeight > 0 {
            place(reactionsBar, at: CGRect(x: x(barWidth), y: top, width: barWidth, height: barHeight))
            reactionsBar.translatesAutoresizingMaskIntoConstraints = true
            reactionsBar.layer.cornerRadius = reactionsBar.bounds.height / 2
            barGlass?.layer.cornerRadius = reactionsBar.bounds.height / 2
            // A layer's colour does not follow the appearance by itself: resolved here, with the
            // traits the menu has once it is on screen, and again when the appearance changes
            // (UIKit lays out again when a trait read in this pass changes).
            reactionsBar.layer.borderColor = theme.strokeLight.resolvedColor(with: traitCollection).cgColor
        }
        // A message too tall for the bar, itself and the card: the card sits at the bottom, over
        // the lower part of it, so the options are always on screen (ENG-41358; the SwiftUI menu's
        // `MessagePopupLayout.frames`).
        var cardTop = bubble.maxY + Metrics.spacing
        if total > bounds.height - Metrics.bottomInset - Metrics.minY {
            cardTop = bounds.height - Metrics.bottomInset - cardHeight
        }
        cardContainer.translatesAutoresizingMaskIntoConstraints = true
        place(cardContainer, at: CGRect(x: x(cardWidth), y: cardTop, width: cardWidth, height: cardHeight))
    }

    /// Puts `view` at `frame` through its bounds and centre, which a transform leaves alone — the
    /// transition moves the parts by transform, and a layout pass in the middle of it must not
    /// fight that (`frame` is undefined under a transform).
    private func place(_ view: UIView, at frame: CGRect) {
        view.bounds.size = frame.size
        let anchor = view.layer.anchorPoint
        view.center = CGPoint(x: frame.minX + frame.width * anchor.x, y: frame.minY + frame.height * anchor.y)
    }

    // MARK: - Motion (``MessagePopupTransition``)

    /// The dim, per appearance, following it while the menu is up (R3).
    static var dim: UIColor { UIColor { dimColor(for: $0.userInterfaceStyle) } }

    nonisolated static func dimColor(for style: UIUserInterfaceStyle) -> UIColor {
        .black.withAlphaComponent(style == .dark ? 0.6 : 0.4)
    }

    /// The bubble's copy lifted, while the menu is up: 3% larger, its top corner on the bubble's
    /// side held where it is, so it grows away from the bar.
    var liftTransform: CGAffineTransform {
        let lift = MessagePopupTransition.Motion.lift
        let grow = CGSize(width: copyFrame.width * (lift - 1) / 2, height: copyFrame.height * (lift - 1) / 2)
        let dx: CGFloat
        switch alignment {
        case .right: dx = -grow.width
        case .left: dx = grow.width
        case .center: dx = 0
        }
        return CGAffineTransform(translationX: dx, y: grow.height).scaledBy(x: lift, y: lift)
    }

    /// The bubble's copy over the pressed row, where it starts and where it settles back to.
    var sourceTransform: CGAffineTransform {
        CGAffineTransform(translationX: anchor.midX - copyFrame.midX, y: anchor.midY - copyFrame.midY)
    }

    /// The emoji buttons from the bar's corner on the bubble's side outward — the order they pop in.
    var emojiButtonsFromCorner: [UIButton] {
        let corner = reactionsBar.layer.anchorPoint.x * reactionsBar.bounds.width
        return emojiButtons.enumerated()
            .sorted { a, b in
                let da = abs(a.element.center.x - corner), db = abs(b.element.center.x - corner)
                return da == db ? a.offset < b.offset : da < db
            }
            .map(\.element)
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        // The copy goes on screen in this same frame: the row's bubble is never on screen twice.
        source?.setMenuSourceHidden(true)
    }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        restoreSource()
    }

    /// Shows the pressed row's bubble again — when the dismissal's motion ends, or when the menu
    /// went without one.
    func restoreSource() {
        source?.setMenuSourceHidden(false)
    }

    // MARK: - Actions

    /// "More" only navigates: as the last row it expands the rest, as the header it collapses them.
    private func moreTapped() {
        setExpanded(!isExpanded, animated: true)
    }

    private func optionTapped(_ index: Int) {
        let option = options[index]
        dismiss(animated: true) { [onOption] in onOption?(option) }
    }

    private func reactionTapped(_ emoji: String) {
        dismiss(animated: true) { [onReaction] in onReaction?(emoji) }
    }

    /// The add-reaction button only raises "add reaction": the list decides, in Kotlin's order, and
    /// dismisses this popup itself (`CometChatMessageList.kt:4475-4482`; emojikeyboard plan §5).
    private func addTapped() {
        onAddReaction?()
    }

    /// Test seam — a tap on the add-reaction button.
    func tapAddReactionForTesting() { addTapped() }

    @objc private func backgroundTapped() { dismiss(animated: true) }

    /// Test seam — a tap on the option at `index` of the full list.
    func tapOptionForTesting(_ id: String) {
        guard let index = options.firstIndex(where: { $0.id == id }) else { return }
        let option = options[index]
        onOption?(option)
    }
}

extension MessagePopupViewController: UIViewControllerTransitioningDelegate {
    func animationController(forPresented presented: UIViewController, presenting: UIViewController,
                             source: UIViewController) -> (any UIViewControllerAnimatedTransitioning)? {
        let transition = MessagePopupTransition(.present)
        self.transition = transition
        return transition
    }

    func animationController(forDismissed dismissed: UIViewController) -> (any UIViewControllerAnimatedTransitioning)? {
        let transition = MessagePopupTransition(.dismiss)
        self.transition = transition
        return transition
    }
}

/// One menu row — v5's `MessagePopupViewController` cell: 44 tall, 16 in, the title then the glyph
/// (`:376-451`); Body regular `textPrimary`, the glyph `iconTintPrimary`, an option's own colours
/// over them.
@MainActor
final class MessageMenuRow: UIControl {
    let option: CometChatMessageOption
    let titleLabel = UILabel()
    let iconView = UIImageView()
    /// The "More" row's chevron, after the glyph — the 12-pt box that turns, with the symbol
    /// centred in it; `nil` on every other row.
    private(set) var chevronView: UIView?
    /// The chevron points down — this row heads an expanded group — else on, toward the trailing
    /// edge. Animatable.
    var isDisclosed = false {
        didSet { turnChevron() }
    }

    init(option: CometChatMessageOption, theme t: CometChatUIKitTheme, hasDisclosure: Bool = false) {
        self.option = option
        super.init(frame: .zero)
        backgroundColor = option.backgroundColor ?? .clear
        titleLabel.text = option.title
        titleLabel.font = t.bodyRegular
        titleLabel.textColor = option.titleColor ?? t.textPrimary
        iconView.image = option.icon?.withRenderingMode(.alwaysTemplate)
        iconView.tintColor = option.iconTintColor ?? t.iconTintPrimary
        iconView.contentMode = .scaleAspectFit
        let row = UIStackView(arrangedSubviews: [titleLabel, iconView])
        row.spacing = MessagePopupViewController.Metrics.rowSpacing
        row.alignment = .center
        row.isUserInteractionEnabled = false
        cometChatEmbed(row, insets: UIEdgeInsets(top: 0, left: 16, bottom: 0, right: 16))
        NSLayoutConstraint.activate([
            heightAnchor.constraint(greaterThanOrEqualToConstant: MessagePopupViewController.Metrics.rowHeight),
            iconView.widthAnchor.constraint(equalToConstant: MessagePopupViewController.Metrics.iconSize),
            iconView.heightAnchor.constraint(equalToConstant: MessagePopupViewController.Metrics.iconSize),
        ])
        if hasDisclosure {
            let size = MessagePopupViewController.Metrics.chevronSize
            let symbol = UIImageView(image: UIImage(
                systemName: "chevron.down",
                withConfiguration: UIImage.SymbolConfiguration(pointSize: size, weight: .semibold)))
            symbol.tintColor = iconView.tintColor
            // The symbol at its own size, centred: laid out by frame, so the box is the constraint's
            // 12 pt and not the symbol's alignment rectangle.
            symbol.contentMode = .center
            let chevron = UIView()
            symbol.frame = chevron.bounds
            symbol.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            chevron.addSubview(symbol)
            row.addArrangedSubview(chevron)
            NSLayoutConstraint.activate([
                chevron.widthAnchor.constraint(equalToConstant: MessagePopupViewController.Metrics.chevronSize),
                chevron.heightAnchor.constraint(equalToConstant: MessagePopupViewController.Metrics.chevronSize),
            ])
            chevronView = chevron
            turnChevron()
        }
        isAccessibilityElement = true
        accessibilityLabel = option.title
        accessibilityTraits = .button
        accessibilityIdentifier = "cometchat.messageMenu.option.\(option.id)"
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    /// The chevron's turn for a state and a layout direction: none disclosed, else a quarter turn
    /// toward the trailing edge — the right in a left-to-right layout, the left in a right-to-left one.
    static func chevronTransform(disclosed: Bool,
                                 layoutDirection: UIUserInterfaceLayoutDirection) -> CGAffineTransform {
        guard !disclosed else { return .identity }
        return CGAffineTransform(rotationAngle: layoutDirection == .rightToLeft ? .pi / 2 : -.pi / 2)
    }

    private func turnChevron() {
        chevronView?.transform = Self.chevronTransform(disclosed: isDisclosed,
                                                       layoutDirection: effectiveUserInterfaceLayoutDirection)
    }

    /// The direction is only known in a window, and can change there.
    override func layoutSubviews() {
        super.layoutSubviews()
        turnChevron()
    }
}

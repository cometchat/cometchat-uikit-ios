import SwiftUI
import UIKit
import CometChatCore

// The message list's three pinned AI surfaces and the agent greeting (plan §2.3; states 32–34,
// 38). Behaviour is Compose's — `CometChatAIConversationStarterView.kt`,
// `CometChatAISmartRepliesView.kt`, `CometChatAIConversationSummaryView.kt` and
// `MessageListHelpers.kt` `DefaultEmptyView`; where each sits is `CometChatMessageList.kt`'s
// (the starter in the empty state `:1683-1728`, the summary over the top of the rows
// `:2041-2069`, smart replies over the bottom `:2071-2118`). The look is v5's
// (`AI Conversation Starter/`, `AI Smart Replies/`, `AI Shared Views/`, `AI Summarizer/`,
// `Shared/Helpers/AIAssistantIntroductionView.swift`). None of it fetches: the store does, and
// these render its values (CometChatCore `MessageListAI.swift`).

/// v5's `CometChatSpacing` literals (v6 has no spacing tokens — CometChatUI.md §1.2), v5's
/// literal sizes, and Compose's placement insets.
enum MessageListAIMetrics {
    static let p: CGFloat = 2          // p
    static let p1: CGFloat = 4         // p1
    static let p2: CGFloat = 8         // p2
    static let p3: CGFloat = 12        // p3
    static let p4: CGFloat = 16        // p4
    static let p5: CGFloat = 20        // p5
    static let p6: CGFloat = 24        // p6
    /// v5's shimmer sweep (`CometChatShimmer.swift:24-31`).
    static let shimmerDuration: TimeInterval = 0.9
    /// v5's `applyCornerRadiusAndShadow` defaults (`UIView+Extensions.swift:406-410`).
    static let shadowRadius: CGFloat = 10
    static let shadowOffset = CGSize(width: 1, height: 1)
    /// Compose's placement: the starter centred in the empty state, 16 in (`CometChatMessageList.kt:1706-1711`);
    /// the summary 16 / 8 in from the top (`:2048-2052`); smart replies 8 in from the bottom (`:2093-2097`).
    static let starterInset: CGFloat = 16
    static let summaryInsets = EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16)
    static let smartRepliesInsets = EdgeInsets(top: 8, leading: 8, bottom: 8, trailing: 8)

    static func shadowColor(_ scheme: ColorScheme) -> Color {
        CometChatColorScheme.color(CometChatPalette.color(.messageListAIPanelShadow, scheme == .dark ? .dark : .light))
    }
}

// MARK: - Shimmer

/// v5's shimmer (`CometChatShimmer.swift`, `UIView+Extensions.swift` `startAnimating`): the base
/// colour with a highlight band sweeping left to right every 0.9 s, every placeholder in step.
/// Still, in the base colour, under Reduce Motion — as the sticker keyboard's and the composer's
/// shimmers (android-bugs D-80).
struct MessageListAIShimmer<Shapes: View>: View {
    let base: Color
    let highlight: Color
    let shapes: (AnyShapeStyle) -> Shapes
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.messageListAIShimmerDate) private var pinnedDate

    var body: some View {
        if reduceMotion {
            shapes(Self.fill(base: base, highlight: highlight, progress: nil))
        } else if let pinnedDate {
            shapes(Self.fill(base: base, highlight: highlight, progress: Self.progress(at: pinnedDate)))
        } else {
            TimelineView(.animation) { context in
                shapes(Self.fill(base: base, highlight: highlight, progress: Self.progress(at: context.date)))
            }
        }
    }

    static func progress(at date: Date) -> Double {
        let d = MessageListAIMetrics.shimmerDuration
        return date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: d) / d
    }

    /// v5's gradient at `progress`: base, highlight, base, its stops moving from `[-1, -0.5, 0]`
    /// to `[1, 1.5, 2]` of each shape's width. `nil`: the base alone.
    static func fill(base: Color, highlight: Color, progress: Double?) -> AnyShapeStyle {
        guard let progress else { return AnyShapeStyle(base) }
        let centre = -0.5 + 2 * progress
        return AnyShapeStyle(LinearGradient(
            stops: [.init(color: base, location: 0), .init(color: highlight, location: 0.5),
                    .init(color: base, location: 1)],
            startPoint: UnitPoint(x: centre - 0.5, y: 0.5), endPoint: UnitPoint(x: centre + 0.5, y: 0.5)))
    }
}

extension EnvironmentValues {
    /// Pins the AI surfaces' shimmer to one instant instead of the clock, so a snapshot of it is
    /// the same on every run. `nil` — the default, and always in production — animates.
    @Entry package var messageListAIShimmerDate: Date?
}

// MARK: - Shared chrome

/// The panel's border and height cap — Compose's container modifiers, the same in all three
/// (`CometChatAISmartRepliesView.kt:107-129`).
///
/// The panels float over the rows (appearance spec §6.3 row 16), so the panel's own surface is
/// chrome and follows Core's one gate: `GlassRendering.isMaterial` — glass on the `.glass` path,
/// iOS 26+, Reduce Transparency off, and v5's opaque fill on every other path. The decision is
/// the resolved style's `chromeBackgroundIsMaterial`, as it is for the list, the composer and the
/// header, so one value can be asserted against the UIKit toolkit's.
private struct AIPanelChrome: ViewModifier {
    let background: Color
    let cornerRadius: CGFloat
    let strokeWidth: CGFloat
    let strokeColor: Color
    let maxHeight: CGFloat
    /// v5 shadows the smart-replies and summary panels, not the starter.
    let shadow: Color?
    let label: String
    /// The resolved style's `chromeBackgroundIsMaterial`.
    let material: Bool

    func body(content: Content) -> some View {
        // Master plan §4 ("Theming — narrow by construction"): glass may be tinted, never given a
        // border or a shadow. Both are the fallback's, as v5 draws them; the material carries its
        // own edge and depth. The radius is unchanged — it is the shape the material is cut to,
        // the arrangement the date pill and the new-message indicator already use.
        let drop = material ? nil : shadow
        return content
            .frame(maxWidth: .infinity, alignment: .leading)
            .frame(maxHeight: maxHeight > 0 ? maxHeight : nil, alignment: .top)
            .background { surface }
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius))
            .overlay {
                if strokeWidth > 0, !material {
                    RoundedRectangle(cornerRadius: cornerRadius).strokeBorder(strokeColor, lineWidth: strokeWidth)
                }
            }
            .shadow(color: drop ?? .clear, radius: drop == nil ? 0 : MessageListAIMetrics.shadowRadius,
                    x: MessageListAIMetrics.shadowOffset.width, y: MessageListAIMetrics.shadowOffset.height)
            .accessibilityElement(children: .contain)
            .accessibilityLabel(label)
    }

    /// Glass where the gate says so; otherwise v5's opaque fill.
    @ViewBuilder private var surface: some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius)
        if material, #available(iOS 26.0, *) {
            shape.fill(.clear).glassEffect(.regular, in: shape)
        } else {
            shape.fill(background)
        }
    }
}

/// With a height cap, the content scrolls inside it when it does not fit (Compose's `LazyColumn`
/// under `heightIn(max:)`); without one it is drawn whole.
private struct AIPanelContent<Content: View>: View {
    let maxHeight: CGFloat
    @ViewBuilder let content: () -> Content

    var body: some View {
        if maxHeight > 0 {
            ViewThatFits(in: .vertical) {
                content()
                ScrollView { content() }
            }
        } else {
            content()
        }
    }
}

/// The error text all three draw — "Something went wrong." unless given, centred, v5's inset
/// (`CometChatAISmartReply.swift:187-204`).
private struct AIPanelErrorText: View {
    let text: String
    let font: Font
    let color: Color
    let minHeight: CGFloat

    var body: some View {
        Text(text)
            .font(font)
            .foregroundStyle(color)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity, minHeight: minHeight)
            .padding(.horizontal, MessageListAIMetrics.p6)
            .padding(.vertical, MessageListAIMetrics.p2)
            .accessibilityLabel(CometChatStrings.a11yError(text))
    }
}

/// The ✕ — v5's `xmark` in a fixed box (smart replies 20, summary 16), drawn as the UIKit button
/// draws it (`ComposerButtonGlyph`).
///
/// A plain-style button hit-tests only what it draws, so the thin strokes alone took a tap
/// (ENG-57480). The tap target is a 44 × 44 square centred on the glyph; the glyph, its box and the
/// header's layout are unchanged. The callers raise the header over the panel's content
/// (`zIndex`) so the square's lower half, which reaches past the header, is not covered by it.
private struct AIPanelCloseButton: View {
    let box: CGFloat
    let tint: Color
    let label: String
    let action: (() -> Void)?

    var body: some View {
        Button { action?() } label: {
            ComposerButtonGlyph(image: Image(systemName: "xmark"), tint: tint, box: box,
                                uiImage: UIImage(systemName: "xmark"))
                .cometChatMinimumHitArea()
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}

// MARK: - Conversation starter (state 32)

/// AI-generated openers for an empty chat — Compose's `CometChatAIConversationStarterView`
/// (`CometChatAIConversationStarterView.kt:73-152`), drawn as v5's `CometChatAIConversationStarter`:
/// leading-aligned pills that hug their text (`AIConversationStarterCell.swift:40-74`).
///
/// Nothing is drawn while `.idle`. Loaded with no starters draws the (clear) container alone.
public struct CometChatAIConversationStarterView: View {
    let uiState: ConversationStarterUIState
    let style: CometChatAIConversationStarterStyle
    let errorText: String?
    let loadingView: (() -> AnyView)?
    let errorView: (() -> AnyView)?
    let itemView: ((String, Int) -> AnyView)?
    let onClick: ((String, Int) -> Void)?

    /// - Parameters:
    ///   - uiState: Idle (nothing), loading, the starters, or an error.
    ///   - errorText: Replaces "Something went wrong.".
    ///   - loadingView: Replaces the shimmer.
    ///   - errorView: Replaces the error text.
    ///   - itemView: Draws one starter; the tap still reaches `onClick`.
    ///   - onClick: A starter was tapped, with its position.
    public init(uiState: ConversationStarterUIState = .idle, style: CometChatAIConversationStarterStyle = .init(),
                errorText: String? = nil, loadingView: (() -> AnyView)? = nil, errorView: (() -> AnyView)? = nil,
                itemView: ((String, Int) -> AnyView)? = nil, onClick: ((String, Int) -> Void)? = nil) {
        self.uiState = uiState; self.style = style; self.errorText = errorText
        self.loadingView = loadingView; self.errorView = errorView; self.itemView = itemView; self.onClick = onClick
    }

    @Environment(\.cometChatTheme) private var theme
    @Environment(\.colorScheme) private var colorScheme
    // The gate's inputs, handed to the resolved style, as the composer's view hands them to
    // `ResolvedComposerStyle`. The panels are public views an integrator may place outside the
    // list, so they read the path themselves rather than taking the list's resolved flag.
    @Environment(\.cometChatRenderPath) private var renderPath
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    public var body: some View {
        if !uiState.isIdle {
            let s = ResolvedAIConversationStarterStyle(style, theme: theme, colorScheme: colorScheme,
                                                                  renderPath: renderPath, reduceTransparency: reduceTransparency)
            AIPanelContent(maxHeight: s.maxHeight) { content(s) }
                .modifier(AIPanelChrome(background: s.backgroundColor, cornerRadius: s.cornerRadius,
                                        strokeWidth: s.strokeWidth, strokeColor: s.strokeColor,
                                        maxHeight: s.maxHeight, shadow: nil,
                                        label: CometChatStrings.a11yAIConversationStarters,
                                        material: s.chromeBackgroundIsMaterial))
                .accessibilityIdentifier("cometchat.messageList.conversationStarter")
        }
    }

    @ViewBuilder private func content(_ s: ResolvedAIConversationStarterStyle) -> some View {
        switch uiState {
        case .idle:
            EmptyView()
        case .loading:
            if let loadingView { loadingView() } else { shimmer(s) }
        case .error:
            if let errorView { errorView() } else {
                // v5's error view: p2 in, the label p2 in again, 120 tall (`CometChatAIConversationStarter.swift:144-157`).
                AIPanelErrorText(text: errorText ?? CometChatStrings.somethingWentWrong, font: s.errorStateFont,
                                 color: s.errorStateTextColor, minHeight: 120)
                    .padding(.vertical, MessageListAIMetrics.p2)
            }
        case .loaded(let starters):
            // v5's table: p2 above, p below (`:77-82`).
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(starters.enumerated()), id: \.offset) { index, starter in
                    item(starter, index, s)
                }
            }
            .padding(.top, MessageListAIMetrics.p2)
            .padding(.bottom, MessageListAIMetrics.p)
        }
    }

    /// v5's cell: the pill p1 above and below, p at the sides, as wide as its text; the text p2 /
    /// p5 inside (`AIConversationStarterCell.swift:45-61`).
    private func item(_ starter: String, _ index: Int, _ s: ResolvedAIConversationStarterStyle) -> some View {
        Button { onClick?(starter, index) } label: {
            if let itemView { itemView(starter, index) } else {
                Text(starter)
                    .font(s.itemFont)
                    .foregroundStyle(s.itemTextColor)
                    .multilineTextAlignment(.leading)
                    .padding(.vertical, MessageListAIMetrics.p2)
                    .padding(.horizontal, MessageListAIMetrics.p5)
                    .background(s.itemBackgroundColor, in: RoundedRectangle(cornerRadius: s.itemCornerRadius))
                    .overlay {
                        if s.itemStrokeWidth > 0 {
                            RoundedRectangle(cornerRadius: s.itemCornerRadius)
                                .strokeBorder(s.itemStrokeColor, lineWidth: s.itemStrokeWidth)
                        }
                    }
                    .contentShape(RoundedRectangle(cornerRadius: s.itemCornerRadius))
            }
        }
        .buttonStyle(.plain)
        .padding(.vertical, MessageListAIMetrics.p1)
        .padding(.horizontal, MessageListAIMetrics.p)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityLabel(CometChatStrings.a11yConversationStarter(starter))
        .accessibilityIdentifier("cometchat.messageList.conversationStarter.\(index)")
    }

    /// v5's `CometChatAIConversationStarterShimmer`: three pills 200, 250 and 300 wide, 30 tall,
    /// corner 15, in a 120-tall view p2 below the top and p above the bottom
    /// (`CometChatAIConversationStarterShimmer.swift:37-55`; `CometChatAIConversationStarter.swift:100-107`).
    private func shimmer(_ s: ResolvedAIConversationStarterStyle) -> some View {
        MessageListAIShimmer(base: s.shimmerBaseColor, highlight: s.shimmerHighlightColor) { fill in
            VStack(alignment: .leading, spacing: 0) {
                ForEach([CGFloat(200), 250, 300], id: \.self) { width in
                    RoundedRectangle(cornerRadius: 15).fill(fill)
                        .frame(width: width, height: 30)
                        .padding(.vertical, MessageListAIMetrics.p1)
                        .padding(.leading, MessageListAIMetrics.p)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: 120, alignment: .topLeading)
            .frame(height: 120, alignment: .top)
            .clipped()
        }
        .padding(.top, MessageListAIMetrics.p2)
        .padding(.bottom, MessageListAIMetrics.p)
    }
}

// MARK: - Smart replies (state 33)

/// Suggested replies to the last incoming message — Compose's `CometChatAISmartRepliesView`
/// (`CometChatAISmartRepliesView.kt:85-175`), drawn as v5's `CometChatAISmartReply`: a titled
/// panel with a ✕ and one full-width row per reply (`CometChatAISmartReply.swift:80-129`,
/// `AIRepliesCell.swift:30-53`).
///
/// Nothing is drawn while `.idle`. Loaded with no replies draws the title and ✕ over nothing
/// (android-bugs.md L117).
public struct CometChatAISmartRepliesView: View {
    let uiState: SmartRepliesUIState
    let style: CometChatAISmartRepliesStyle
    let title: String?
    let errorText: String?
    let loadingView: (() -> AnyView)?
    let errorView: (() -> AnyView)?
    let itemView: ((String, Int) -> AnyView)?
    let onClick: ((String, Int) -> Void)?
    let onCloseClick: (() -> Void)?

    /// - Parameters:
    ///   - title: Replaces "Smart Replies".
    ///   - onClick: A reply was tapped, with its position.
    ///   - onCloseClick: The ✕ was tapped.
    public init(uiState: SmartRepliesUIState = .idle, style: CometChatAISmartRepliesStyle = .init(),
                title: String? = nil, errorText: String? = nil, loadingView: (() -> AnyView)? = nil,
                errorView: (() -> AnyView)? = nil, itemView: ((String, Int) -> AnyView)? = nil,
                onClick: ((String, Int) -> Void)? = nil, onCloseClick: (() -> Void)? = nil) {
        self.uiState = uiState; self.style = style; self.title = title; self.errorText = errorText
        self.loadingView = loadingView; self.errorView = errorView; self.itemView = itemView
        self.onClick = onClick; self.onCloseClick = onCloseClick
    }

    @Environment(\.cometChatTheme) private var theme
    @Environment(\.colorScheme) private var colorScheme
    // The gate's inputs, handed to the resolved style, as the composer's view hands them to
    // `ResolvedComposerStyle`. The panels are public views an integrator may place outside the
    // list, so they read the path themselves rather than taking the list's resolved flag.
    @Environment(\.cometChatRenderPath) private var renderPath
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    public var body: some View {
        if !uiState.isIdle {
            let s = ResolvedAISmartRepliesStyle(style, theme: theme, colorScheme: colorScheme,
                                                           renderPath: renderPath, reduceTransparency: reduceTransparency)
            VStack(alignment: .leading, spacing: 0) {
                // Over the content, so the ✕'s 44-pt tap target is not covered (ENG-57480).
                header(s).zIndex(1)
                AIPanelContent(maxHeight: s.maxHeight) { content(s) }
                    .padding(.top, MessageListAIMetrics.p2)
            }
            .modifier(AIPanelChrome(background: s.backgroundColor, cornerRadius: s.cornerRadius,
                                    strokeWidth: s.strokeWidth, strokeColor: s.strokeColor,
                                    maxHeight: s.maxHeight, shadow: s.shadowColor,
                                    label: CometChatStrings.a11yAISmartReplies,
                                    material: s.chromeBackgroundIsMaterial))
            .accessibilityIdentifier("cometchat.messageList.smartReplies")
        }
    }

    /// v5: the title p3 from the top and leading, one line, p3 before the 20 × 20 ✕, which is p3
    /// from the top and trailing (`CometChatAISmartReply.swift:96-103`).
    private func header(_ s: ResolvedAISmartRepliesStyle) -> some View {
        HStack(alignment: .top, spacing: MessageListAIMetrics.p3) {
            Text(title ?? CometChatStrings.smartReplies)
                .font(s.titleFont)
                .foregroundStyle(s.titleTextColor)
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityAddTraits(.isHeader)
            AIPanelCloseButton(box: 20, tint: s.closeIconTint, label: CometChatStrings.a11yCloseSmartReplies,
                               action: onCloseClick)
                .accessibilityIdentifier("cometchat.messageList.smartReplies.close")
        }
        .padding(.top, MessageListAIMetrics.p3)
        .padding(.horizontal, MessageListAIMetrics.p3)
    }

    @ViewBuilder private func content(_ s: ResolvedAISmartRepliesStyle) -> some View {
        switch uiState {
        case .idle:
            EmptyView()
        case .loading:
            if let loadingView { loadingView() } else { shimmer(s) }
        case .error:
            if let errorView { errorView() } else {
                // v5: the error view p2 above the bottom, its label p2 in and 200 tall (`:187-204`).
                AIPanelErrorText(text: errorText ?? CometChatStrings.somethingWentWrong, font: s.errorStateFont,
                                 color: s.errorStateTextColor, minHeight: 200)
                    .padding(.bottom, MessageListAIMetrics.p2)
            }
        case .loaded(let replies):
            // v5's table: p3 above the bottom (`:104-107`).
            VStack(spacing: 0) {
                ForEach(Array(replies.enumerated()), id: \.offset) { index, reply in
                    item(reply, index, s)
                }
            }
            .padding(.bottom, MessageListAIMetrics.p3)
        }
    }

    /// v5's `AIRepliesCell`: the row p1 above and below, p3 at the sides; the text p2 / p3 inside
    /// (`AIRepliesCell.swift:38-52`; styled at `CometChatAISmartReply.swift:224-233`).
    private func item(_ reply: String, _ index: Int, _ s: ResolvedAISmartRepliesStyle) -> some View {
        Button { onClick?(reply, index) } label: {
            if let itemView { itemView(reply, index) } else {
                Text(reply)
                    .font(s.itemFont)
                    .foregroundStyle(s.itemTextColor)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, MessageListAIMetrics.p2)
                    .padding(.horizontal, MessageListAIMetrics.p3)
                    .background(s.itemBackgroundColor, in: RoundedRectangle(cornerRadius: s.itemCornerRadius))
                    .overlay {
                        if s.itemStrokeWidth > 0 {
                            RoundedRectangle(cornerRadius: s.itemCornerRadius)
                                .strokeBorder(s.itemStrokeColor, lineWidth: s.itemStrokeWidth)
                        }
                    }
                    .contentShape(RoundedRectangle(cornerRadius: s.itemCornerRadius))
            }
        }
        .buttonStyle(.plain)
        .padding(.vertical, MessageListAIMetrics.p1)
        .padding(.horizontal, MessageListAIMetrics.p3)
        .accessibilityLabel(CometChatStrings.a11ySmartReply(reply))
        .accessibilityIdentifier("cometchat.messageList.smartReply.\(index)")
    }

    /// v5's `CometChatAISmartRepliesShimmer`: three rows 63 tall, corner 8, inset p3 at the
    /// sides, in a 217-tall view p above the bottom (`CometChatAISmartRepliesShimmer.swift:36-49`;
    /// `CometChatAISmartReply.swift:139-144`).
    private func shimmer(_ s: ResolvedAISmartRepliesStyle) -> some View {
        MessageListAIShimmer(base: s.shimmerBaseColor, highlight: s.shimmerHighlightColor) { fill in
            VStack(spacing: 0) {
                ForEach(0..<3, id: \.self) { _ in
                    RoundedRectangle(cornerRadius: 8).fill(fill)
                        .frame(height: 63)
                        .padding(.vertical, MessageListAIMetrics.p1)
                        .padding(.horizontal, MessageListAIMetrics.p3)
                }
            }
            .frame(height: 217, alignment: .top)
            .clipped()
        }
        .padding(.bottom, MessageListAIMetrics.p)
    }
}

// MARK: - Conversation summary (state 34)

/// A summary of the unread messages — Compose's `CometChatAIConversationSummaryView`
/// (`CometChatAIConversationSummaryView.kt:81-175`), drawn as v5's `CometChatAIConversationSummary`:
/// a title and ✕ over the text, straight on the panel (`CometChatAIConversationSummary.swift:74-125`).
///
/// Nothing is drawn while `.idle`.
public struct CometChatAIConversationSummaryView: View {
    let uiState: ConversationSummaryUIState
    let style: CometChatAIConversationSummaryStyle
    let title: String?
    let errorText: String?
    let loadingView: (() -> AnyView)?
    let errorView: (() -> AnyView)?
    let summaryView: ((String) -> AnyView)?
    let onCloseClick: (() -> Void)?

    /// - Parameters:
    ///   - title: Replaces "Conversation Summary".
    ///   - summaryView: Draws the summary text.
    ///   - onCloseClick: The ✕ was tapped.
    public init(uiState: ConversationSummaryUIState = .idle, style: CometChatAIConversationSummaryStyle = .init(),
                title: String? = nil, errorText: String? = nil, loadingView: (() -> AnyView)? = nil,
                errorView: (() -> AnyView)? = nil, summaryView: ((String) -> AnyView)? = nil,
                onCloseClick: (() -> Void)? = nil) {
        self.uiState = uiState; self.style = style; self.title = title; self.errorText = errorText
        self.loadingView = loadingView; self.errorView = errorView; self.summaryView = summaryView
        self.onCloseClick = onCloseClick
    }

    @Environment(\.cometChatTheme) private var theme
    @Environment(\.colorScheme) private var colorScheme
    // The gate's inputs, handed to the resolved style, as the composer's view hands them to
    // `ResolvedComposerStyle`. The panels are public views an integrator may place outside the
    // list, so they read the path themselves rather than taking the list's resolved flag.
    @Environment(\.cometChatRenderPath) private var renderPath
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    public var body: some View {
        if !uiState.isIdle {
            let s = ResolvedAIConversationSummaryStyle(style, theme: theme, colorScheme: colorScheme,
                                                                  renderPath: renderPath, reduceTransparency: reduceTransparency)
            VStack(alignment: .leading, spacing: 0) {
                // Over the content, so the ✕'s 44-pt tap target is not covered (ENG-57480).
                header(s).zIndex(1)
                AIPanelContent(maxHeight: s.maxHeight) { content(s) }
            }
            .modifier(AIPanelChrome(background: s.backgroundColor, cornerRadius: s.cornerRadius,
                                    strokeWidth: s.strokeWidth, strokeColor: s.strokeColor,
                                    maxHeight: s.maxHeight, shadow: s.shadowColor,
                                    label: CometChatStrings.a11yAIConversationSummary,
                                    material: s.chromeBackgroundIsMaterial))
            .accessibilityIdentifier("cometchat.messageList.conversationSummary")
        }
    }

    /// v5: the title p3 from the top and p4 from the leading edge, one line, running up to the
    /// 16 × 16 ✕, which is p3 from the top and p4 from the trailing edge
    /// (`CometChatAIConversationSummary.swift:84-95`).
    private func header(_ s: ResolvedAIConversationSummaryStyle) -> some View {
        HStack(alignment: .top, spacing: 0) {
            Text(title ?? CometChatStrings.conversationSummary)
                .font(s.titleFont)
                .foregroundStyle(s.titleTextColor)
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityAddTraits(.isHeader)
            AIPanelCloseButton(box: 16, tint: s.closeIconTint, label: CometChatStrings.a11yCloseConversationSummary,
                               action: onCloseClick)
                .accessibilityIdentifier("cometchat.messageList.conversationSummary.close")
        }
        .padding(.top, MessageListAIMetrics.p3)
        .padding(.horizontal, MessageListAIMetrics.p4)
    }

    @ViewBuilder private func content(_ s: ResolvedAIConversationSummaryStyle) -> some View {
        switch uiState {
        case .idle:
            EmptyView()
        case .loading:
            if let loadingView { loadingView() } else { shimmer(s) }
        case .error:
            if let errorView { errorView() } else {
                // v5: the error view p2 below the title, its label p2 in and 162 tall (`:175-196`).
                AIPanelErrorText(text: errorText ?? CometChatStrings.somethingWentWrong, font: s.errorStateFont,
                                 color: s.errorStateTextColor, minHeight: 162)
                    .padding(.top, MessageListAIMetrics.p2)
            }
        case .loaded(let summary):
            // v5: the text p2 below the title, p4 at the sides, p3 above the bottom (`:97-101`).
            Group {
                if let summaryView { summaryView(summary) } else {
                    Text(summary)
                        .font(s.itemFont)
                        .foregroundStyle(s.itemTextColor)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .accessibilityLabel(CometChatStrings.a11ySummary(summary))
                }
            }
            .background(s.itemBackgroundColor, in: RoundedRectangle(cornerRadius: s.itemCornerRadius))
            .overlay {
                if s.itemStrokeWidth > 0 {
                    RoundedRectangle(cornerRadius: s.itemCornerRadius).strokeBorder(s.itemStrokeColor, lineWidth: s.itemStrokeWidth)
                }
            }
            .padding(.top, MessageListAIMetrics.p2)
            .padding(.horizontal, MessageListAIMetrics.p4)
            .padding(.bottom, MessageListAIMetrics.p3)
        }
    }

    /// v5's `CometChatAIConversationSummaryShimmer`: seven bars 16 tall, corner 8, each p1 above
    /// and below and p3 at the sides, in a 160-tall view p2 below the title, p2 at the sides and
    /// p3 above the bottom (`CometChatAIConversationSummaryShimmer.swift:36-49`;
    /// `CometChatAIConversationSummary.swift:135-140`).
    private func shimmer(_ s: ResolvedAIConversationSummaryStyle) -> some View {
        MessageListAIShimmer(base: s.shimmerBaseColor, highlight: s.shimmerHighlightColor) { fill in
            VStack(spacing: 0) {
                ForEach(0..<7, id: \.self) { _ in
                    RoundedRectangle(cornerRadius: 8).fill(fill)
                        .frame(height: 16)
                        .padding(.vertical, MessageListAIMetrics.p1)
                        .padding(.horizontal, MessageListAIMetrics.p3)
                }
            }
            .frame(height: 160, alignment: .top)
            .clipped()
        }
        .padding(.top, MessageListAIMetrics.p2)
        .padding(.horizontal, MessageListAIMetrics.p2)
        .padding(.bottom, MessageListAIMetrics.p3)
    }
}

// MARK: - Agent greeting (state 38)

/// An empty agent chat — Compose's `DefaultEmptyView` with `isAgentChat` (`MessageListHelpers.kt:137-236`),
/// drawn as v5's `AIAssistantIntroductionView`: the agent's 60 pt avatar, the greeting and the
/// introduction, and the suggested messages as centred rows of chips, 20 apart and 20 in from
/// each side (`AIAssistantIntroductionView.swift:15-132`).
///
/// The copy is Compose's rule (Core `MessageListEmptyCopy`). v5's labels are one line; these wrap,
/// as Compose's do, so Dynamic Type never truncates them (CometChatUI.md §2.1).
struct MessageListAgentGreeting: View {
    let copy: MessageListEmptyCopy
    let name: String
    let avatarURL: URL?
    let onSuggestionClick: (String) -> Void

    @Environment(\.cometChatTheme) private var theme
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let c = theme.colors(for: colorScheme), t = theme.typography
        VStack(spacing: 20) {
            // v5's default `AvatarStyle`: `extendedPrimary500`, white Heading2 bold (`AvatarStyle.swift:14-25`).
            CometChatAvatar(title: name, url: avatarURL, size: 60, backgroundColor: c.avatarFallbackBackground,
                            textColor: c.avatarFallbackText, font: t.heading2Bold)
                .accessibilityHidden(true)
            VStack(spacing: 6) {
                Text(copy.title)
                    .font(t.heading4Medium)
                    .foregroundStyle(c.textPrimary)
                Text(copy.subtitle)
                    .font(t.bodyRegular)
                    .foregroundStyle(c.textTertiary)
            }
            .multilineTextAlignment(.center)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(CometChatStrings.a11yText(copy.title, copy.subtitle))
            .accessibilityIdentifier("cometchat.messageList.agentGreeting.text")
            if !copy.suggestedMessages.isEmpty {
                // v5's collection is 200 tall (`:129`); the chips start at its top.
                AgentSuggestionFlow {
                    ForEach(Array(copy.suggestedMessages.enumerated()), id: \.offset) { index, suggestion in
                        chip(suggestion, index)
                    }
                }
                .frame(maxWidth: .infinity, minHeight: 200, alignment: .top)
            }
        }
        .padding(.horizontal, 20)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityIdentifier("cometchat.messageList.agentGreeting")
    }

    /// v5's `OptionCell` (`AIAssistantIntroductionView.swift:195-270`): Body regular
    /// `textSecondary`, then a 14 pt medium `arrow.right` in `iconTintSecondary`, 6 apart, 12 / 8
    /// inside a `background1` pill, corner 20, 1 pt `strokeDefault` border.
    private func chip(_ suggestion: String, _ index: Int) -> some View {
        let c = theme.colors(for: colorScheme)
        let arrow = Self.arrowSize(dynamicTypeSize: dynamicTypeSize)
        return Button { onSuggestionClick(suggestion) } label: {
            HStack(spacing: 6) {
                Text(suggestion)
                    .font(theme.typography.bodyRegular)
                    .foregroundStyle(c.textSecondary)
                    .multilineTextAlignment(.center)
                Image(systemName: "arrow.right")
                    .font(.system(size: arrow, weight: .medium))
                    .foregroundStyle(c.iconTintSecondary)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, MessageListAIMetrics.p3)
            .padding(.vertical, MessageListAIMetrics.p2)
            .background(c.background1, in: RoundedRectangle(cornerRadius: 20))
            .overlay { RoundedRectangle(cornerRadius: 20).strokeBorder(c.strokeDefault, lineWidth: 1) }
            .contentShape(RoundedRectangle(cornerRadius: 20))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(suggestion)
        .accessibilityIdentifier("cometchat.messageList.agentSuggestion.\(index)")
    }

    /// v5's 14 pt symbol, scaled as the type scale scales — `UIFontMetrics.default`, uncapped
    /// (appearance spec §2).
    static func arrowSize(dynamicTypeSize: DynamicTypeSize) -> CGFloat {
        let traits = UITraitCollection(preferredContentSizeCategory: UIContentSizeCategory(dynamicTypeSize))
        return UIFontMetrics.default.scaledValue(for: 14, compatibleWith: traits)
    }
}

/// v5's `CenteredCollectionViewFlowLayout` (`AIAssistantIntroductionView.swift:287-331`): chips
/// fill rows left to right, 12 apart, rows 8 apart, each row centred; a chip is at most the
/// width less 40 (`:179`).
struct AgentSuggestionFlow: Layout {
    var spacing: CGFloat = 12
    var lineSpacing: CGFloat = 8
    var widthInset: CGFloat = 40

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? .infinity
        let rows = rows(width: width, subviews: subviews)
        let height = rows.reduce(0) { $0 + $1.height } + CGFloat(max(rows.count - 1, 0)) * lineSpacing
        let widest = rows.map(\.width).max() ?? 0
        return CGSize(width: proposal.width ?? widest, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for row in rows(width: bounds.width, subviews: subviews) {
            var x = bounds.minX + max(0, (bounds.width - row.width) / 2)
            for (index, size) in zip(row.indexes, row.sizes) {
                subviews[index].place(at: CGPoint(x: x, y: y + (row.height - size.height) / 2), anchor: .topLeading,
                                      proposal: ProposedViewSize(size))
                x += size.width + spacing
            }
            y += row.height + lineSpacing
        }
    }

    struct Row { var indexes: [Int] = []; var sizes: [CGSize] = []; var width: CGFloat = 0; var height: CGFloat = 0 }

    func rows(width: CGFloat, subviews: Subviews) -> [Row] {
        let cap = width.isFinite ? max(width - widthInset, 0) : .infinity
        var rows: [Row] = []
        var current = Row()
        for index in subviews.indices {
            let ideal = subviews[index].sizeThatFits(.unspecified)
            let size = ideal.width > cap ? subviews[index].sizeThatFits(ProposedViewSize(width: cap, height: nil)) : ideal
            let needed = current.indexes.isEmpty ? size.width : current.width + spacing + size.width
            if !current.indexes.isEmpty && needed > width {
                rows.append(current)
                current = Row()
            }
            current.width = current.indexes.isEmpty ? size.width : current.width + spacing + size.width
            current.indexes.append(index)
            current.sizes.append(size)
            current.height = max(current.height, size.height)
        }
        if !current.indexes.isEmpty { rows.append(current) }
        return rows
    }
}

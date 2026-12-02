import SwiftUI

/// **The pure message header** — "bring your own data".
///
/// Renders a `MessageHeaderState` with no SDK, no session and no network, which is
/// what lets the Storybook show every state from fixtures. The connected component
/// in `CometChatSwiftUI` owns the store and renders this.
///
/// Behaviour is Android **Compose**'s (plans/ios-uikit-v6-messageheader §1.0); the
/// look is the iOS-standard one (ENG-57382): three separate elements float over the
/// content — a back circle, an identity pill (avatar, title, subtitle) that takes the
/// remaining width, and a trailing pill of 44pt buttons. Each is Liquid Glass on iOS 26
/// and the theme's opaque fill on iOS 18–25. Sizes: `MessageHeaderMetrics`.
///
/// One view tree. The subtitle changes on every typing event, and a `switch` per
/// state would rebuild the title stack each time (traps.md); regions change by value.
public struct CometChatMessageHeader: View {

    // Data
    let state: MessageHeaderState
    // Style
    let style: CometChatMessageHeaderStyle
    // Visibility — Compose's `hide*` flags and defaults
    let hideBackIcon: Bool
    let hideUserStatus: Bool
    let hideGroupStatus: Bool
    let hideVideoCallButton: Bool
    let hideVoiceCallButton: Bool
    let hideNewChatButton: Bool
    let hideChatHistoryButton: Bool
    let hideMenuIcon: Bool
    // Options — Compose's `MenuItem`s as the Kit's `MenuOption` + `onOptionSelected`
    let options: [MenuOption]?
    let onOptionSelected: ((MenuOption) -> Void)?
    // Slots — Compose's six, in its (User?, Group?) shape over value types
    let leadingView: MessageHeaderSlot?
    let titleView: MessageHeaderSlot?
    let subtitleView: MessageHeaderSlot?
    let trailingView: MessageHeaderSlot?
    let auxiliaryView: MessageHeaderSlot?
    let itemView: MessageHeaderSlot?
    // Formatters
    let lastSeenTextFormatter: ((ChatUser) -> String)?
    let dateTimeFormatter: (any CometChatDateTimeFormatter)?
    // Callbacks
    let onBack: (() -> Void)?
    let onNewChatClick: (() -> Void)?
    let onChatHistoryClick: (() -> Void)?
    // The call buttons, handed in (see `init`)
    let callButtons: ((_ showVoice: Bool, _ showVideo: Bool) -> AnyView)?

    /// - Parameter callButtons: how the auxiliary region draws the call buttons,
    ///   given which of the two to show. The pure layer cannot build connected
    ///   buttons, so the connected header supplies them — and supplies them only
    ///   when calling is enabled and a call can be shown (plan D6). `nil` means no
    ///   call buttons, whatever the `hide*` flags say. Not an Android parameter.
    public init(
        state: MessageHeaderState,
        style: CometChatMessageHeaderStyle = .init(),
        hideBackIcon: Bool = false,
        hideUserStatus: Bool = false,
        hideGroupStatus: Bool = false,
        hideVideoCallButton: Bool = true,
        hideVoiceCallButton: Bool = true,
        hideNewChatButton: Bool = true,
        hideChatHistoryButton: Bool = true,
        hideMenuIcon: Bool = true,
        options: [MenuOption]? = nil,
        onOptionSelected: ((MenuOption) -> Void)? = nil,
        leadingView: MessageHeaderSlot? = nil,
        titleView: MessageHeaderSlot? = nil,
        subtitleView: MessageHeaderSlot? = nil,
        trailingView: MessageHeaderSlot? = nil,
        auxiliaryView: MessageHeaderSlot? = nil,
        itemView: MessageHeaderSlot? = nil,
        lastSeenTextFormatter: ((ChatUser) -> String)? = nil,
        dateTimeFormatter: (any CometChatDateTimeFormatter)? = nil,
        onBack: (() -> Void)? = nil,
        onNewChatClick: (() -> Void)? = nil,
        onChatHistoryClick: (() -> Void)? = nil,
        callButtons: ((_ showVoice: Bool, _ showVideo: Bool) -> AnyView)? = nil
    ) {
        self.state = state; self.style = style
        self.hideBackIcon = hideBackIcon; self.hideUserStatus = hideUserStatus
        self.hideGroupStatus = hideGroupStatus
        self.hideVideoCallButton = hideVideoCallButton; self.hideVoiceCallButton = hideVoiceCallButton
        self.hideNewChatButton = hideNewChatButton; self.hideChatHistoryButton = hideChatHistoryButton
        self.hideMenuIcon = hideMenuIcon
        self.options = options; self.onOptionSelected = onOptionSelected
        self.leadingView = leadingView; self.titleView = titleView; self.subtitleView = subtitleView
        self.trailingView = trailingView; self.auxiliaryView = auxiliaryView; self.itemView = itemView
        self.lastSeenTextFormatter = lastSeenTextFormatter; self.dateTimeFormatter = dateTimeFormatter
        self.onBack = onBack
        self.onNewChatClick = onNewChatClick; self.onChatHistoryClick = onChatHistoryClick
        self.callButtons = callButtons
    }

    @Environment(\.cometChatTheme) private var theme
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.cometChatRenderPath) private var renderPath
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.displayScale) private var displayScale
    @Environment(\.cometChatReferenceDate) private var referenceDate
    @Environment(\.cometChatMessageHeaderVerticalInset) private var verticalInset
    @Environment(\.cometChatMessageHeaderRowLayout) private var rowLayout
    @Environment(\.calendar) private var calendar
    @Environment(\.timeZone) private var timeZone
    @Environment(\.locale) private var locale

    // Hidden if the initialiser says so OR the environment does — a subtree may
    // hide more, never silently reveal less.
    @Environment(\.cometChatHiddenMessageHeaderElements) private var hiddenElements

    // Modifier-supplied slots. An explicit initialiser argument wins.
    @Environment(\.cometChatMessageHeaderLeadingView) private var envLeadingView
    @Environment(\.cometChatMessageHeaderTitleView) private var envTitleView
    @Environment(\.cometChatMessageHeaderSubtitleView) private var envSubtitleView
    @Environment(\.cometChatMessageHeaderTrailingView) private var envTrailingView
    @Environment(\.cometChatMessageHeaderAuxiliaryView) private var envAuxiliaryView
    @Environment(\.cometChatMessageHeaderItemView) private var envItemView

    private typealias M = MessageHeaderMetrics
    private typealias Row = MessageHeaderMetrics.Row

    /// The elements the header draws, leading to trailing (ENG-57382 §3).
    enum Element: Equatable { case back, identity, trailing }

    var flags: MessageHeaderFlags {
        MessageHeaderFlags(hideBackIcon: hideBackIcon || hiddenElements.contains(.backIcon),
                           hideUserStatus: hideUserStatus || hiddenElements.contains(.userStatus),
                           hideGroupStatus: hideGroupStatus || hiddenElements.contains(.groupStatus),
                           hideVideoCallButton: hideVideoCallButton || hiddenElements.contains(.videoCallButton),
                           hideVoiceCallButton: hideVoiceCallButton || hiddenElements.contains(.voiceCallButton),
                           hideNewChatButton: hideNewChatButton || hiddenElements.contains(.newChatButton),
                           hideChatHistoryButton: hideChatHistoryButton || hiddenElements.contains(.chatHistoryButton),
                           hideMenuIcon: hideMenuIcon || hiddenElements.contains(.menuIcon))
    }

    var visibility: MessageHeaderVisibility {
        // The connected layer hands in call buttons only when calling is enabled and
        // a call can be shown, so their presence stands for both terms here.
        .composeParity(flags: flags, state: state, hasOptions: !(options ?? []).isEmpty,
                       callingEnabled: callButtons != nil, callCanBeShown: callButtons != nil)
    }

    var resolved: ResolvedMessageHeaderStyle {
        .init(style, theme: theme, colorScheme: colorScheme, renderPath: renderPath,
              reduceTransparency: reduceTransparency, displayScale: displayScale, rowLayout: rowLayout)
    }

    /// The back circle when back shows; the identity pill always; the trailing pill only when
    /// it has something to hold — otherwise the identity pill takes its space.
    var elements: [Element] {
        let v = visibility
        return (v.back ? [.back] : []) + [.identity] + (hasTrailingContent(v) ? [.trailing] : [])
    }

    private func hasTrailingContent(_ v: MessageHeaderVisibility) -> Bool {
        (auxiliaryView ?? envAuxiliaryView) != nil || hasDefaultAuxiliary(v) || v.menu
            || (trailingView ?? envTrailingView) != nil
    }

    private func hasDefaultAuxiliary(_ v: MessageHeaderVisibility) -> Bool {
        v.voiceCall || v.videoCall || v.newChat || v.chatHistory
    }

    public var body: some View {
        let s = resolved
        Group {
            if let item = itemView ?? envItemView {
                item(state.user, state.group)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else if rowLayout {
                row(s)
            } else {
                floating(s)
            }
        }
        // As tall as its content, never taller: a button's tap area would otherwise claim
        // any spare height offered.
        .fixedSize(horizontal: false, vertical: true)
        .padding(.vertical, rowLayout ? verticalInset : M.verticalPadding)
        .frame(maxWidth: .infinity, minHeight: rowLayout ? Row.minHeight : M.headerHeight)
        // Only the row layout has a bar. Its background reaches under the status bar; its
        // content does not. Glass on iOS 26+, v5's opaque bar everywhere else (plan D3).
        .background {
            if rowLayout {
                Color.clear
                    .cometChatGlassChrome(opaqueColor: s.backgroundColor)
                    .ignoresSafeArea(edges: .top)
            }
        }
    }

    // MARK: - The three elements (ENG-57382 §3)

    /// No strip: the back circle, the identity pill and the trailing pill float on their
    /// own, and whatever is under the header shows between them. `HStack` mirrors the row
    /// in a right-to-left layout.
    @ViewBuilder private func floating(_ s: ResolvedMessageHeaderStyle) -> some View {
        let v = visibility
        HStack(alignment: .center, spacing: M.elementSpacing) {
            if v.back { backCircle(s) }
            identityPill(s, badge: v.groupBadge)
            if hasTrailingContent(v) {
                trailingPill(s, v)
                    // The trailing pill never shrinks; a long name truncates instead.
                    .fixedSize()
            }
        }
        .padding(.horizontal, M.sideMargin)
    }

    private func backCircle(_ s: ResolvedMessageHeaderStyle) -> some View {
        Button { onBack?() } label: {
            // `chevron.backward` mirrors itself in a right-to-left layout.
            (s.backIcon ?? Image(systemName: "chevron.backward"))
                .font(.system(size: M.backGlyphPointSize, weight: .semibold))
                .foregroundStyle(s.backIconTint)
                .frame(width: M.backDiameter, height: M.backDiameter)
                .contentShape(MessageHeaderElementShape(cornerRadius: s.elementCornerRadius))
        }
        .buttonStyle(.plain)
        .messageHeaderElement(s)
        .accessibilityLabel(CometChatStrings.back)
        .accessibilityIdentifier("cometchat.back")
    }

    private func identityPill(_ s: ResolvedMessageHeaderStyle, badge: Bool) -> some View {
        HStack(spacing: M.avatarToText) {
            leading(s, badge: badge, inset: M.badgeInset)
            titleStack(s, spacing: M.titleToSubtitle)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.leading, M.identityLeadingInset)
        .padding(.trailing, M.identityTrailingInset)
        .padding(.vertical, M.identityVerticalInset)
        // At least the circle's height; a larger text size grows it, never clips it.
        .frame(maxWidth: .infinity, minHeight: M.elementHeight, alignment: .leading)
        .messageHeaderElement(s)
    }

    /// v5's order (plan D1): the auxiliary group, the ⋯, then the trailing slot — each
    /// button 44pt wide, so a pill holding one is a 44pt circle.
    private func trailingPill(_ s: ResolvedMessageHeaderStyle, _ v: MessageHeaderVisibility) -> some View {
        let aux = auxiliaryView ?? envAuxiliaryView
        let trail = trailingView ?? envTrailingView
        return HStack(spacing: 0) {
            // A custom auxiliary view replaces the call AND the AI buttons.
            if let aux {
                aux(state.user, state.group).frame(minWidth: M.trailingButtonWidth, minHeight: M.elementHeight)
            } else if hasDefaultAuxiliary(v) {
                if (v.voiceCall || v.videoCall), let callButtons {
                    callButtons(v.voiceCall, v.videoCall)
                }
                if v.newChat {
                    iconButton(s.newChatIcon, tint: s.newChatIconTint, pill: true,
                               label: CometChatStrings.newChat,
                               id: "cometchat.messageHeader.newChat") { onNewChatClick?() }
                }
                if v.chatHistory {
                    iconButton(s.chatHistoryIcon, tint: s.chatHistoryIconTint, pill: true,
                               label: CometChatStrings.chatHistory,
                               id: "cometchat.messageHeader.chatHistory") { onChatHistoryClick?() }
                }
            }
            if v.menu { menu(s, pill: true) }
            if let trail {
                trail(state.user, state.group).frame(minWidth: M.trailingButtonWidth, minHeight: M.elementHeight)
            }
        }
        .frame(minHeight: M.elementHeight)
        .messageHeaderElement(s)
    }

    // MARK: - The row layout (the call log details screen)

    @ViewBuilder private func row(_ s: ResolvedMessageHeaderStyle) -> some View {
        let v = visibility
        HStack(spacing: 0) {
            if v.back {
                // v5's whole 48pt leading column is the tap target — 16 · glyph · 12.
                CometChatBackButton(icon: s.backIcon, tint: s.backIconTint,
                                    tapArea: EdgeInsets(top: 0, leading: Row.edgeInset,
                                                        bottom: 0, trailing: Row.backToAvatar)) {
                    onBack?()
                }
            }
            leading(s, badge: v.groupBadge, inset: Row.badgeInset)
                .padding(.leading, v.back ? 0 : Row.edgeInset)
            titleStack(s, spacing: Row.titleToSubtitle)
                .padding(.leading, Row.avatarToTitle)
            Spacer(minLength: Row.avatarToTitle)
            rowTrailing(s, v)
                .padding(.trailing, Row.edgeInset)
        }
    }

    @ViewBuilder private func rowTrailing(_ s: ResolvedMessageHeaderStyle,
                                          _ v: MessageHeaderVisibility) -> some View {
        let aux = auxiliaryView ?? envAuxiliaryView
        let trail = trailingView ?? envTrailingView
        if hasTrailingContent(v) {
            HStack(spacing: Row.trailingSpacing) {
                if let aux { aux(state.user, state.group) }
                else if hasDefaultAuxiliary(v) {
                    // Compose's `DefaultAuxiliaryView` (`:481-548`): the call buttons, then new
                    // chat, then chat history — each by its own flag.
                    HStack(spacing: Row.aiButtonSpacing) {
                        if (v.voiceCall || v.videoCall), let callButtons {
                            callButtons(v.voiceCall, v.videoCall)
                        }
                        if v.newChat {
                            iconButton(s.newChatIcon, tint: s.newChatIconTint, pill: false,
                                       label: CometChatStrings.newChat,
                                       id: "cometchat.messageHeader.newChat") { onNewChatClick?() }
                        }
                        if v.chatHistory {
                            iconButton(s.chatHistoryIcon, tint: s.chatHistoryIconTint, pill: false,
                                       label: CometChatStrings.chatHistory,
                                       id: "cometchat.messageHeader.chatHistory") { onChatHistoryClick?() }
                        }
                    }
                }
                if v.menu { menu(s, pill: false) }
                if let trail { trail(state.user, state.group) }
            }
            .frame(maxWidth: Row.trailingMaxWidth, alignment: .trailing)
            .fixedSize(horizontal: true, vertical: false)
        }
    }

    // MARK: - Shared parts

    @ViewBuilder private func leading(_ s: ResolvedMessageHeaderStyle, badge: Bool, inset: CGFloat) -> some View {
        if let slot = leadingView ?? envLeadingView {
            slot(state.user, state.group)
        } else {
            CometChatAvatar(title: name, url: avatarURL, size: s.avatarSize,
                            backgroundColor: s.avatarBackground, textColor: s.avatarTextColor,
                            font: s.avatarFont)
                .overlay(alignment: .bottomTrailing) {
                    if badge, let group = state.group,
                       let b = CometChatGroupTypeBadge(
                           type: group.type, size: s.badgeSize, ringWidth: s.badgeRingWidth,
                           ringColor: s.badgeRingColor,
                           discColor: group.type == .private ? s.privateBadgeColor : s.passwordBadgeColor,
                           glyphTint: s.badgeGlyphTint,
                           icon: group.type == .private ? s.privateGroupIcon : s.protectedGroupIcon) {
                        b.padding(.trailing, inset).padding(.bottom, inset)
                    }
                }
        }
    }

    @ViewBuilder private func titleStack(_ s: ResolvedMessageHeaderStyle, spacing: CGFloat) -> some View {
        let customTitle = titleView ?? envTitleView
        let customSubtitle = subtitleView ?? envSubtitleView
        let subtitle = subtitleText
        let isTyping: Bool = { if case .typing = resolvedSubtitle { return true }; return false }()

        let stack = VStack(alignment: .leading, spacing: spacing) {
            if let customTitle {
                customTitle(state.user, state.group)
            } else {
                Text(name)
                    .font(s.titleTextStyle)
                    .foregroundStyle(s.titleTextColor)
                    .lineLimit(1)
                    .truncationMode(.tail)
            }
            if let customSubtitle {
                customSubtitle(state.user, state.group)
            } else if let subtitle {
                Text(subtitle)
                    .font(isTyping ? s.typingIndicatorTextStyle : s.subtitleTextStyle)
                    .foregroundStyle(isTyping ? s.typingIndicatorTextColor : s.subtitleTextColor)
                    .lineLimit(1)
            }
        }

        if customTitle == nil && customSubtitle == nil {
            // One element: the name is the label, the subtitle the value, so
            // VoiceOver reads "Team Leads, Private Group — 5 Members" in one stop.
            stack
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(accessibilityName)
                .accessibilityValue(subtitle ?? "")
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("cometchat.messageHeader.title")
        } else {
            stack.accessibilityElement(children: .combine)
        }
    }

    /// The ⋯ opens a native menu on one tap, as v5's does (plan D8).
    private func menu(_ s: ResolvedMessageHeaderStyle, pill: Bool) -> some View {
        Menu {
            ForEach(options ?? []) { o in
                Button(role: o.isDestructive ? .destructive : nil) {
                    onOptionSelected?(o)
                } label: {
                    if let img = o.systemImage { Label(o.title, systemImage: img) } else { Text(o.title) }
                }
            }
        } label: {
            glyph(s.menuIcon, tint: s.menuIconTint, pill: pill, rowSize: Row.menuButtonSize)
        }
        .accessibilityLabel(CometChatStrings.menu)
        .accessibilityIdentifier("cometchat.messageHeader.menu")
    }

    private func iconButton(_ icon: Image, tint: Color, pill: Bool, label: String, id: String,
                            action: @escaping () -> Void) -> some View {
        Button(action: action) { glyph(icon, tint: tint, pill: pill, rowSize: Row.aiButtonSize) }
            .buttonStyle(.plain)
            .accessibilityLabel(label)
            .accessibilityIdentifier(id)
    }

    /// In the pill: a 20pt glyph in a 44pt-wide, 44pt-tall button. In the row: v5's 17pt
    /// glyph in its `rowSize` square, with a 44pt hit area.
    @ViewBuilder private func glyph(_ icon: Image, tint: Color, pill: Bool, rowSize: CGFloat) -> some View {
        if pill {
            icon.font(.system(size: M.trailingGlyphPointSize))
                .foregroundStyle(tint)
                .frame(width: M.trailingButtonWidth, height: M.elementHeight)
                .contentShape(Rectangle())
        } else {
            icon.font(.system(size: Row.glyphPointSize))
                .foregroundStyle(tint)
                .frame(width: rowSize, height: rowSize)
                .cometChatMinimumHitArea()
        }
    }

    // MARK: - Derived values

    var name: String { state.user?.name ?? state.group?.name ?? "" }
    var avatarURL: URL? { state.user?.avatarURL ?? state.group?.avatarURL }

    var accessibilityName: String {
        guard visibility.groupBadge, let group = state.group else { return name }
        switch group.type {
        case .private:  return "\(name), \(CometChatStrings.privateGroup)"
        case .password: return "\(name), \(CometChatStrings.passwordGroup)"
        case .public:   return name
        }
    }

    var resolvedSubtitle: HeaderSubtitle {
        HeaderSubtitleResolver.resolve(state, hideUserStatus: flags.hideUserStatus)
    }

    var subtitleText: String? {
        var cal = calendar
        cal.timeZone = timeZone
        return MessageHeaderText.subtitle(resolvedSubtitle, state: state, ladder: .compose,
                                          formatter: dateTimeFormatter,
                                          lastSeenTextFormatter: lastSeenTextFormatter,
                                          now: referenceDate ?? Date(), calendar: cal, locale: locale)
    }
}

// MARK: - Previews

#Preview("Message header — user, group, badge") {
    VStack(spacing: 0) {
        CometChatMessageHeader(state: .sample(.userOnline))
        CometChatMessageHeader(state: .sample(.userLastSeenMinutes))
        CometChatMessageHeader(state: .sample(.groupPrivate))
        CometChatMessageHeader(state: .sample(.groupPassword), hideBackIcon: true)
    }
    .cometChatReferenceDate(MessageHeaderState.sampleNow)
}

extension EnvironmentValues {
    /// The row layout's top and bottom inset — `MessageHeaderMetrics.Row.verticalInset` unless
    /// set. Internal: the call log details screen sets v5's 2.5 there, where a 60-pt avatar sits
    /// in a 65-pt row (WS-07 CLD-2).
    @Entry var cometChatMessageHeaderVerticalInset: CGFloat = MessageHeaderMetrics.Row.verticalInset
    /// Whether the header keeps v5's one-row layout on a bar instead of the three elements.
    /// Internal: only the call log details screen sets it, where the header is page content
    /// rather than the screen's bar (ENG-57382, decision 4).
    @Entry var cometChatMessageHeaderRowLayout: Bool = false
}

import SwiftUI

// The row. Content layer — deliberately NOT glass.
//
// The look is iOS v5's `CometChatListItem` as the call log configures it (V5CL:250-330): a
// 48-pt avatar · the name, in `error` when the call was missed · a 16-pt direction icon and
// the date, 5 pt below · a call-back glyph. Insets 12 / 16 / 12 / 16, 12 between the columns,
// 5 between the lines (gaps.md CX7). No status text, no duration, no selection. The words
// come from Core's `CallLogsText`; the date is handed in, already written.
//
// The row is two controls side by side — the row itself and the call-back button — never one
// nested in the other, so each keeps its own tap and its own VoiceOver element.

public struct CallLogListItem: View {
    private let log: ChatCallLog
    private let dateText: String
    private let providedStyle: ResolvedCallLogListItemStyle?
    private let sparseStyle: CallLogListItemStyle
    private let showsCallButton: Bool
    private let leadingView: ((ChatCallLog) -> AnyView)?
    private let titleView: ((ChatCallLog) -> AnyView)?
    private let subtitleView: ((ChatCallLog) -> AnyView)?
    private let trailingView: ((ChatCallLog) -> AnyView)?
    private let icons: CallLogIcons
    private let onItemClick: ((ChatCallLog) -> Void)?
    private let onCallIconClick: ((ChatCallLog) -> Void)?

    /// Build a row against the ambient theme with a **sparse** style whose unset properties
    /// fall back to the theme at render time.
    ///
    /// - Parameters:
    ///   - dateText: the date line, from `CallLogsText.date(for:…)` — the row formats nothing.
    ///   - onCallIconClick: the call-back button's action. A group log shows the button only
    ///     when this is set (plan D13).
    public init(log: ChatCallLog,
                dateText: String,
                style: CallLogListItemStyle = .init(),
                leadingView: ((ChatCallLog) -> AnyView)? = nil,
                titleView: ((ChatCallLog) -> AnyView)? = nil,
                subtitleView: ((ChatCallLog) -> AnyView)? = nil,
                trailingView: ((ChatCallLog) -> AnyView)? = nil,
                incomingCallIcon: (() -> AnyView)? = nil,
                outgoingCallIcon: (() -> AnyView)? = nil,
                missedCallIcon: (() -> AnyView)? = nil,
                audioCallIcon: (() -> AnyView)? = nil,
                videoCallIcon: (() -> AnyView)? = nil,
                onItemClick: ((ChatCallLog) -> Void)? = nil,
                onCallIconClick: ((ChatCallLog) -> Void)? = nil) {
        self.log = log; self.dateText = dateText
        self.providedStyle = nil; self.sparseStyle = style
        self.showsCallButton = CallLogListItem.showsCallButton(for: log, hasHandler: onCallIconClick != nil)
        self.leadingView = leadingView; self.titleView = titleView
        self.subtitleView = subtitleView; self.trailingView = trailingView
        self.icons = CallLogIcons(incoming: incomingCallIcon, outgoing: outgoingCallIcon,
                                  missed: missedCallIcon, audio: audioCallIcon, video: videoCallIcon)
        self.onItemClick = onItemClick; self.onCallIconClick = onCallIconClick
    }

    /// Internal fast path: `CometChatCallLogs` resolves the style once for the whole list and
    /// decides the button's visibility itself.
    init(log: ChatCallLog, dateText: String, style: ResolvedCallLogListItemStyle,
         showsCallButton: Bool,
         leadingView: ((ChatCallLog) -> AnyView)?, titleView: ((ChatCallLog) -> AnyView)?,
         subtitleView: ((ChatCallLog) -> AnyView)?, trailingView: ((ChatCallLog) -> AnyView)?,
         icons: CallLogIcons,
         onItemClick: ((ChatCallLog) -> Void)?, onCallIconClick: ((ChatCallLog) -> Void)?) {
        self.log = log; self.dateText = dateText
        self.providedStyle = style; self.sparseStyle = .init()
        self.showsCallButton = showsCallButton
        self.leadingView = leadingView; self.titleView = titleView
        self.subtitleView = subtitleView; self.trailingView = trailingView
        self.icons = icons
        self.onItemClick = onItemClick; self.onCallIconClick = onCallIconClick
    }

    /// Plan D13: a group log's call-back button is hidden unless someone handles its tap —
    /// v5's did nothing, silently, and Android's dials a group as if it were a user (CA6).
    static func showsCallButton(for log: ChatCallLog, hasHandler: Bool) -> Bool {
        !log.isGroupCall || hasHandler
    }

    @Environment(\.cometChatTheme) private var theme
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var style: ResolvedCallLogListItemStyle {
        providedStyle ?? ResolvedCallLogListItemStyle(sparseStyle, theme: theme, colorScheme: colorScheme)
    }

    /// The trailing column: the slot, else the call-back button where D13 allows one.
    private var hasTrailing: Bool { trailingView != nil || showsCallButton }

    /// The call-back glyph's point size. v5 sets an unconfigured symbol on a 24-pt button,
    /// which draws it at its natural 17 pt rather than stretching it (V5CL:310-323).
    static let callGlyphPointSize: CGFloat = 17
    /// The direction icon's point size: v5 aspect-fits the symbol into a 16-pt image view
    /// (`CallUtils.swift`:163-167), and the arrows' natural box is 17 × 15 at 17 pt.
    static let directionGlyphPointSize: CGFloat = 16

    public var body: some View {
        let s = style
        Group {
            if dynamicTypeSize.isAccessibilitySize { stacked(s) } else { inline(s) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(s.backgroundColor)
        // Two elements: the row, with Core's label, and the call-back button.
        .accessibilityElement(children: .contain)
    }

    private func inline(_ s: ResolvedCallLogListItemStyle) -> some View {
        HStack(spacing: 0) {
            main {
                HStack(spacing: 12) {
                    leading(s)
                    VStack(alignment: .leading, spacing: 5) {
                        title(s, lineLimit: 1)
                        subtitle(s, lineLimit: 1)
                    }
                    Spacer(minLength: 8)
                }
                .padding(EdgeInsets(top: 12, leading: 16, bottom: 12, trailing: hasTrailing ? 0 : 16))
            }
            if hasTrailing {
                trailing(s).padding(.trailing, 16)
            }
        }
    }

    /// Accessibility sizes: the name gets the full width and as many lines as it needs; the
    /// call-back button stays level with the avatar.
    private func stacked(_ s: ResolvedCallLogListItemStyle) -> some View {
        ZStack(alignment: .topTrailing) {
            main {
                VStack(alignment: .leading, spacing: 8) {
                    leading(s)
                    title(s, lineLimit: nil)
                    subtitle(s, lineLimit: nil)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(EdgeInsets(top: 12, leading: 16, bottom: 12, trailing: 16))
            }
            if hasTrailing {
                trailing(s)
                    .frame(height: s.avatarSize)
                    .padding(.top, 12).padding(.trailing, 16)
            }
        }
    }

    /// The row's element, as the UIKit cell names it (`CometChatCallLogListItem`), so a UI test finds
    /// a row the same way in either toolkit.
    static let rowIdentifier = CallLogsAccessibilityID.row

    /// The row's own control. A plain view when nobody handles the tap.
    @ViewBuilder private func main<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        let label = content()
            .contentShape(.rect)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(CallLogsText.accessibilityLabel(for: log))
            .accessibilityIdentifier(Self.rowIdentifier)
        if onItemClick != nil {
            Button { itemClicked() } label: { label }
                .buttonStyle(.plain)
                .accessibilityLabel(CallLogsText.accessibilityLabel(for: log))
                .accessibilityIdentifier(Self.rowIdentifier)
        } else {
            label
        }
    }

    /// What the row's control does — its `Button` calls exactly this.
    func itemClicked() { onItemClick?(log) }

    /// What the call-back button does — its `Button` calls exactly this.
    func callIconClicked() { onCallIconClick?(log) }

    @ViewBuilder private func leading(_ s: ResolvedCallLogListItemStyle) -> some View {
        if let leadingView {
            leadingView(log)
        } else {
            CometChatAvatar(title: log.counterpart.name, url: log.counterpart.avatarURL, size: s.avatarSize,
                            backgroundColor: s.avatarBackground, textColor: s.avatarTextColor,
                            font: s.avatarFont)
        }
    }

    @ViewBuilder private func title(_ s: ResolvedCallLogListItemStyle, lineLimit: Int?) -> some View {
        if let titleView { titleView(log) } else {
            Text(log.counterpart.name)
                .font(s.titleFont)
                .foregroundStyle(log.direction == .missed ? s.missedCallTitleColor : s.titleColor)
                .lineLimit(lineLimit)
        }
    }

    @ViewBuilder private func subtitle(_ s: ResolvedCallLogListItemStyle, lineLimit: Int?) -> some View {
        if let subtitleView { subtitleView(log) } else {
            HStack(spacing: 5) {
                directionIcon(s)
                Text(dateText).font(s.dateFont).foregroundStyle(s.dateColor).lineLimit(lineLimit)
            }
        }
    }

    @ViewBuilder private func directionIcon(_ s: ResolvedCallLogListItemStyle) -> some View {
        switch log.direction {
        case .incoming:
            if let slot = icons.incoming { slot() } else {
                CallLogGlyph(image: s.incomingCallIcon, isSymbol: s.incomingIconIsSymbol,
                             tint: s.incomingCallIconTint, box: 16, pointSize: Self.directionGlyphPointSize)
                    // The arrows point the way the call went; right-to-left mirrors them (plan §4 state 15).
                    .flipsForRightToLeftLayoutDirection(true)
                    .accessibilityIdentifier(CallLogsAccessibilityID.direction("incoming"))
            }
        case .outgoing:
            if let slot = icons.outgoing { slot() } else {
                CallLogGlyph(image: s.outgoingCallIcon, isSymbol: s.outgoingIconIsSymbol,
                             tint: s.outgoingCallIconTint, box: 16, pointSize: Self.directionGlyphPointSize)
                    .flipsForRightToLeftLayoutDirection(true)
                    .accessibilityIdentifier(CallLogsAccessibilityID.direction("outgoing"))
            }
        case .missed:
            if let slot = icons.missed { slot() } else {
                CallLogGlyph(image: s.missedCallIcon, isSymbol: s.missedIconIsSymbol,
                             tint: s.missedCallIconTint, box: 16, pointSize: Self.directionGlyphPointSize)
                    .flipsForRightToLeftLayoutDirection(true)
                    .accessibilityIdentifier(CallLogsAccessibilityID.direction("missed"))
            }
        }
    }

    @ViewBuilder private func trailing(_ s: ResolvedCallLogListItemStyle) -> some View {
        if let trailingView {
            trailingView(log)
        } else if showsCallButton {
            Button { callIconClicked() } label: {
                callGlyph(s).frame(width: 24, height: 24)
            }
            .buttonStyle(.plain)
            // v5's button is 24 × 24; the target reaches 44 without moving the glyph (CX7).
            .cometChatMinimumHitArea()
            .accessibilityLabel(CometChatStrings.a11yCallBack)
            .accessibilityIdentifier(CallLogsAccessibilityID.callBack)
        }
    }

    @ViewBuilder private func callGlyph(_ s: ResolvedCallLogListItemStyle) -> some View {
        if log.kind == .video {
            if let slot = icons.video { slot() } else {
                CallLogGlyph(image: s.videoCallIcon, isSymbol: true, tint: s.videoCallIconTint,
                             box: 24, pointSize: Self.callGlyphPointSize)
            }
        } else {
            if let slot = icons.audio { slot() } else {
                CallLogGlyph(image: s.audioCallIcon, isSymbol: true, tint: s.audioCallIconTint,
                             box: 24, pointSize: Self.callGlyphPointSize)
            }
        }
    }
}

/// The five icon slots, carried together.
struct CallLogIcons {
    var incoming: (() -> AnyView)?
    var outgoing: (() -> AnyView)?
    var missed: (() -> AnyView)?
    var audio: (() -> AnyView)?
    var video: (() -> AnyView)?
}

/// A tinted icon in a fixed box. An SF Symbol is drawn at a point size, as v5's image views
/// show it; art in the box is stretched to fit (traps.md, "`.resizable().scaledToFit()` on an
/// SF Symbol is not what a v5 image view shows").
struct CallLogGlyph: View {
    let image: Image
    let isSymbol: Bool
    let tint: Color
    let box: CGFloat
    let pointSize: CGFloat

    var body: some View {
        Group {
            if isSymbol {
                image.font(.system(size: pointSize))
            } else {
                image.resizable().scaledToFit()
            }
        }
        .foregroundStyle(tint)
        .frame(width: box, height: box)
        .accessibilityHidden(true)
    }
}

// MARK: - Previews

#Preview("Call log row — directions, kinds, group") {
    VStack(spacing: 0) {
        ForEach(ChatCallLog.samples) {
            CallLogListItem(log: $0, dateText: CallLogsText.date(for: $0, now: ChatCallLog.sampleNow))
        }
    }
}

#Preview("Call log row — extremes, dark, AX3") {
    VStack(spacing: 0) {
        ForEach(ChatCallLog.sampleExtremes) {
            CallLogListItem(log: $0, dateText: CallLogsText.date(for: $0, now: ChatCallLog.sampleNow))
        }
        CallLogListItem(log: ChatCallLog.samples[0],
                        dateText: CallLogsText.date(for: ChatCallLog.samples[0], now: ChatCallLog.sampleNow))
            .environment(\.dynamicTypeSize, .accessibility3)
    }
    .environment(\.colorScheme, .dark)
    .background(CometChatTheme().dark.background1)
}

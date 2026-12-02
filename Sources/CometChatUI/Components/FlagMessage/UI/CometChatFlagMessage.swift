import SwiftUI
import CometChatCore

// The pure flag-message dialog (report/CometChatUI.md). No SDK, no session, no network: it
// renders the reasons, the selection, the remark and the submit's state it is given, and
// reports taps. The connected `CometChatSwiftUI.CometChatFlagMessage` owns the store.
//
// Behaviour is the Kotlin View toolkit's `CometChatFlagMessageDialog` (KD); appearance is
// v5's `CometChatFlagMessage` (V5) — one reason per line, a 90 pt remark field, a borderless
// Cancel, Report at alpha 0.4 until a reason is selected — with Android's X (batch §6.1 A11)
// and, on iOS 26, a Liquid Glass card (§6.1 C1).

/// A centred dialog for reporting a message: a title with a close button, a description, the
/// reasons as single-select chips, an optional remark, Cancel and Report, and an error line.
///
/// ```swift
/// CometChatFlagMessage(reasonsState: .loaded,
///                      reasons: reasons,
///                      selectedReasonID: selected,
///                      remark: $remark,
///                      onReasonSelect: { selected = $0 },
///                      onReportClick: { detail in submit(detail) },
///                      onCancelClick: { dismiss() })
/// ```
///
/// ## Android's behaviour, bugs included
///
/// - The reasons have **no loading, empty or error look** (android-bugs.md B-1): `.loading`,
///   `.failed` and `.loaded` with no reasons all draw no chips and a disabled Report.
/// - **Report stays enabled while `showProgress`** (B-2): the host decides what a second tap does.
/// - **The error line, once shown, stays** while a retry is in flight (K-10).
/// - An unnamed or id-less reason is an **empty chip**, never its id (B-6, K-9).
public struct CometChatFlagMessage: View {

    // Data
    let reasonsState: FlagMessageReasonsState
    let reasons: [FlagReasonItem]
    let selectedReasonID: String?
    let remark: Binding<String>
    let flagState: MessageFlagState
    // Texts
    let title: String?
    let description: String?
    let remarkHint: String?
    let cancelButtonText: String?
    let reportButtonText: String?
    // Visibility
    let showRemarkField: Bool
    let showError: Bool
    let showProgress: Bool
    // Appearance
    let localizationMap: [String: String]
    let style: CometChatFlagMessageStyle
    let dismissOnClickOutside: Bool
    // Callbacks
    let onReasonSelect: ((String) -> Void)?
    let onReportClick: ((FlagMessageDetail) -> Void)?
    let onCancelClick: (() -> Void)?
    let onCloseClick: (() -> Void)?
    let onDismiss: (() -> Void)?

    /// Creates a dialog that draws the given state and reports taps; it holds no data of its own.
    ///
    /// - Parameters:
    ///   - reasonsState: the reasons fetch. Every case draws the same tree: no spinner and no
    ///     text while loading or after a failure (B-1).
    ///   - reasons: the reasons, one chip per line.
    ///   - selectedReasonID: the selected reason; Report is enabled exactly when it is set.
    ///   - remark: the remark, written on every keystroke.
    ///   - flagState: the submit's state; `.inProgress` shows the spinner, as `showProgress` does.
    ///   - title: replaces "Report"; an empty string draws an empty title.
    ///   - description: replaces the line under the title.
    ///   - remarkHint: replaces the remark field's placeholder.
    ///   - cancelButtonText: replaces "Cancel".
    ///   - reportButtonText: replaces "Report".
    ///   - showRemarkField: `false` removes the "Reason (Optional)" label and the field.
    ///   - showError: shows "Failed to report message" under the buttons.
    ///   - showProgress: replaces Report's label with a spinner; the button stays enabled (B-2).
    ///   - localizationMap: reason id (lower-cased) → text, over the built-in texts for `spam`,
    ///     `sexual` and `harassment`.
    ///   - style: the dialog's appearance.
    ///   - dismissOnClickOutside: a tap on the scrim calls `onDismiss`.
    ///   - onReasonSelect: a chip was tapped, with its reason's id.
    ///   - onReportClick: Report was tapped with a reason selected. The detail's `messageID` is
    ///     0 — this layer has no message; the connected dialog fills it.
    ///   - onCancelClick: Cancel was tapped.
    ///   - onCloseClick: the X was tapped.
    ///   - onDismiss: the scrim was tapped and `dismissOnClickOutside` allows it.
    public init(
        reasonsState: FlagMessageReasonsState,
        reasons: [FlagReasonItem] = [],
        selectedReasonID: String? = nil,
        remark: Binding<String> = .constant(""),
        flagState: MessageFlagState = .idle,
        title: String? = nil,
        description: String? = nil,
        remarkHint: String? = nil,
        cancelButtonText: String? = nil,
        reportButtonText: String? = nil,
        showRemarkField: Bool = true,
        showError: Bool = false,
        showProgress: Bool = false,
        localizationMap: [String: String] = [:],
        style: CometChatFlagMessageStyle = .init(),
        dismissOnClickOutside: Bool = false,
        onReasonSelect: ((String) -> Void)? = nil,
        onReportClick: ((FlagMessageDetail) -> Void)? = nil,
        onCancelClick: (() -> Void)? = nil,
        onCloseClick: (() -> Void)? = nil,
        onDismiss: (() -> Void)? = nil
    ) {
        self.reasonsState = reasonsState
        self.reasons = reasons
        self.selectedReasonID = selectedReasonID
        self.remark = remark
        self.flagState = flagState
        self.title = title
        self.description = description
        self.remarkHint = remarkHint
        self.cancelButtonText = cancelButtonText
        self.reportButtonText = reportButtonText
        self.showRemarkField = showRemarkField
        self.showError = showError
        self.showProgress = showProgress
        self.localizationMap = localizationMap
        self.style = style
        self.dismissOnClickOutside = dismissOnClickOutside
        self.onReasonSelect = onReasonSelect
        self.onReportClick = onReportClick
        self.onCancelClick = onCancelClick
        self.onCloseClick = onCloseClick
        self.onDismiss = onDismiss
    }

    @Environment(\.cometChatTheme) private var theme
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.cometChatRenderPath) private var renderPath
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    // Modifier-supplied slots.
    @Environment(\.cometChatFlagMessageTitleView) private var titleView
    @Environment(\.cometChatFlagMessageReasonsView) private var reasonsView
    @Environment(\.cometChatFlagMessageRemarkView) private var remarkView
    @Environment(\.cometChatFlagMessageFooterView) private var footerView

    // MARK: Derived values — read by the body and by tests

    /// Report is enabled exactly when a reason is selected (CD `:153`; KD `:349`).
    var isReportEnabled: Bool { selectedReasonID != nil }
    /// The spinner shows for the host's flag or the store's submit.
    var isShowingProgress: Bool { showProgress || flagState == .inProgress }
    /// The chips' texts, in order — `FlagMessageMapper`'s ladder.
    var reasonTexts: [String] {
        reasons.map { FlagMessageMapper.reasonText($0, localizationMap: localizationMap) }
    }
    var resolvedTitle: String { FlagMessageMapper.title(title) }
    var resolvedDescription: String { FlagMessageMapper.description(description) }
    var resolvedRemarkHint: String { FlagMessageMapper.remarkHint(remarkHint) }
    var resolvedCancelText: String { FlagMessageMapper.cancelButtonText(cancelButtonText) }
    var resolvedReportText: String { FlagMessageMapper.reportButtonText(reportButtonText) }

    var resolved: ResolvedFlagMessageStyle {
        ResolvedFlagMessageStyle(style, theme: theme, colorScheme: colorScheme,
                                 renderPath: renderPath, reduceTransparency: reduceTransparency)
    }

    // MARK: Actions

    /// Report, with a reason selected: the detail, with the remark verbatim — `""` while the
    /// field is hidden (KD `:244-258`). Without a selection nothing happens.
    func report() {
        guard let reasonID = selectedReasonID else { return }
        onReportClick?(FlagMessageDetail(messageID: 0, reasonID: reasonID,
                                         remark: showRemarkField ? remark.wrappedValue : ""))
    }

    func close() { onCloseClick?() }
    func cancel() { onCancelClick?() }

    // MARK: Body

    /// One tree for every state: a chip list of zero or more rows, the spinner by opacity, the
    /// error line as a row — so a `flagState` tick never rebuilds the remark field and kills its
    /// focus (traps.md).
    public var body: some View {
        let s = resolved
        FlagMessageCard(style: style, dismissOnClickOutside: dismissOnClickOutside,
                        onDismiss: { onDismiss?() }) {
            VStack(alignment: .leading, spacing: M.stackSpacing) {
                VStack(alignment: .leading, spacing: M.headerSpacing) {
                    titleLine(s)
                    Text(resolvedDescription)
                        .font(s.subtitleTextStyle)
                        .foregroundStyle(s.subtitleColor)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .accessibilityIdentifier("cometchat.flagMessage.description")
                }
                reasonsRegion(s)
                if showRemarkField {
                    remarkRegion(s)
                }
                footerRegion(s)
                if showError {
                    FlagMessageErrorLine(text: FlagMessageMapper.errorText, style: s)
                }
            }
            .padding(EdgeInsets(top: M.stackSpacing, leading: M.stackSpacing,
                                bottom: M.stackBottomInset, trailing: M.stackSpacing))
        }
    }

    @ViewBuilder private func titleLine(_ s: ResolvedFlagMessageStyle) -> some View {
        if let titleView {
            titleView(resolvedTitle, close)
        } else {
            HStack(spacing: FlagMessageMetrics.headerSpacing) {
                Text(resolvedTitle)
                    .font(s.titleTextStyle)
                    .foregroundStyle(s.titleColor)
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("cometchat.flagMessage.title")
                Button(action: close) {
                    Image(.close)
                        .renderingMode(.template)
                        .resizable()
                        .scaledToFit()
                        .foregroundStyle(s.closeIconColor)
                        .frame(width: FlagMessageMetrics.closeIconSize,
                               height: FlagMessageMetrics.closeIconSize)
                        .cometChatMinimumHitArea()
                }
                .buttonStyle(.plain)
                .accessibilityLabel(CometChatStrings.a11yClose)
                .accessibilityIdentifier("cometchat.flagMessage.close")
            }
        }
    }

    @ViewBuilder private func reasonsRegion(_ s: ResolvedFlagMessageStyle) -> some View {
        let select: (String) -> Void = { onReasonSelect?($0) }
        if let reasonsView {
            reasonsView(reasons, selectedReasonID, select)
        } else {
            let texts = reasonTexts
            FlagMessageReasonsLayout {
                ScrollView {
                    VStack(alignment: .leading, spacing: FlagMessageMetrics.chipSpacing) {
                        ForEach(Array(reasons.enumerated()), id: \.element.id) { index, reason in
                            FlagMessageChipBody(text: texts[index],
                                                isSelected: reason.id == selectedReasonID,
                                                style: s,
                                                action: { select(reason.id) })
                                .accessibilityIdentifier("cometchat.flagMessage.reason.\(reason.id)")
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .scrollBounceBehavior(.basedOnSize)
            }
        }
    }

    @ViewBuilder private func remarkRegion(_ s: ResolvedFlagMessageStyle) -> some View {
        if let remarkView {
            remarkView(remark)
        } else {
            VStack(alignment: .leading, spacing: FlagMessageMetrics.remarkSpacing) {
                Text(FlagMessageMapper.remarkLabel)
                    .font(s.remarkFieldTitleTextStyle)
                    .foregroundStyle(s.remarkFieldTitleTextColor)
                    .accessibilityIdentifier("cometchat.flagMessage.remarkLabel")
                FlagMessageRemarkEditor(text: remark, placeholder: resolvedRemarkHint, style: s)
            }
        }
    }

    @ViewBuilder private func footerRegion(_ s: ResolvedFlagMessageStyle) -> some View {
        if let footerView {
            footerView(isReportEnabled, isShowingProgress, cancel, report)
        } else {
            FlagMessageFooter(cancelText: resolvedCancelText, reportText: resolvedReportText,
                              isReportEnabled: isReportEnabled, showProgress: isShowingProgress,
                              style: s, onCancel: cancel, onReport: report)
        }
    }
}

/// The error line — `error`, `buttonRegular`, as many lines as it needs, announced when it
/// appears (an iOS addition that costs no API).
struct FlagMessageErrorLine: View {
    let text: String
    let style: ResolvedFlagMessageStyle

    var body: some View {
        Text(text)
            .font(style.errorTextStyle)
            .foregroundStyle(style.errorTextColor)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityAddTraits(.isStaticText)
            .accessibilityIdentifier("cometchat.flagMessage.error")
            .onAppear { AccessibilityNotification.Announcement(text).post() }
    }
}

/// The chip list's height: its content plus 10 up to 210, then 210 and scrolling
/// (V5 `:294-307`). An empty list is a 10 pt region. Measured in one pass.
struct FlagMessageReasonsLayout: Layout {
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let list = subviews.first else { return .zero }
        let content = list.sizeThatFits(ProposedViewSize(width: proposal.width, height: nil))
        return CGSize(width: proposal.width ?? content.width, height: Self.height(content: content.height))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(at: bounds.origin, anchor: .topLeading, proposal: ProposedViewSize(bounds.size))
    }

    /// v5's rule: past the cap, the cap; else the content and 10.
    static func height(content: CGFloat) -> CGFloat {
        content > FlagMessageMetrics.reasonsMaxHeight
            ? FlagMessageMetrics.reasonsMaxHeight
            : content + FlagMessageMetrics.reasonsExtraHeight
    }
}

// MARK: - Previews

#Preview("Flag message — reasons, one selected") {
    @Previewable @State var remark = ""
    CometChatFlagMessage(reasonsState: .loaded, reasons: FlagReasonItem.samples,
                         selectedReasonID: "spam", remark: $remark)
}

#Preview("Flag message — submitting, error") {
    CometChatFlagMessage(reasonsState: .loaded, reasons: FlagReasonItem.samples,
                         selectedReasonID: "sexual", flagState: .inProgress, showError: true)
}

private typealias M = FlagMessageMetrics

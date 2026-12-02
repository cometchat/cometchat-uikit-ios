import SwiftUI

// The Call Log details screen, pure: a function of one `ChatCallLog` and the History tab's
// `CallLogsState`. Android's Kit has no such component (plan D11); the layout is v5's
// sample-app screen (`CallLogDetailsVC.swift`:279-327), less its defects (CometChatUI.md §2):
//
//   header (65, 7 below the safe area) · 20 · info card (72) · 12 · tabs (50) · the tab's page
//
// The header is a slot: the connected screen fills it with the connected message header; with
// none, a placeholder draws the counterpart and the pure call buttons. The tabs are internal
// (surface.md §5.1): Participants and Recording read the log, History reads `history`.

/// The details screen's three tabs, in v5's order.
package enum CallLogDetailsTab: Int, CaseIterable, Sendable {
    case participants, recording, history

    var title: String {
        switch self {
        case .participants: CometChatStrings.callLogParticipants
        case .recording:    CometChatStrings.callLogRecording
        case .history:      CometChatStrings.callLogHistory
        }
    }
}

public struct CometChatCallLogDetails: View {

    let callLog: ChatCallLog
    let history: CallLogsState
    let style: CometChatCallLogDetailsStyle
    let title: String?
    let hideToolbar: Bool
    let hideBackButton: Bool
    let dateTimeFormatter: (any CometChatDateTimeFormatter)?
    let headerView: ((ChatCallLog) -> AnyView)?
    let onBack: (() -> Void)?
    let onVoiceCallClick: ((ChatCallLog) -> Void)?
    let onVideoCallClick: ((ChatCallLog) -> Void)?
    let onPlayRecording: ((ChatCallRecording) -> Void)?
    let onDownloadRecording: ((ChatCallRecording) -> Void)?
    let onHistoryLoadMore: (() -> Void)?
    let onHistoryRetry: (() -> Void)?
    /// The recordings, by id, whose download is running — the connected screen's store sets it.
    package var downloadingRecordings: Set<String> = []

    @State private var selectedTab: CallLogDetailsTab

    /// - Parameters:
    ///   - history: the History tab — the calls with this log's counterpart, paged.
    ///   - headerView: replaces the header. The connected screen passes the message header.
    ///   - hideBackButton: shown by default — the screen is pushed (surface.md §5.1).
    ///   - onBack: the back button's action; unset, the screen dismisses itself.
    ///   - onVoiceCallClick / onVideoCallClick: the placeholder header's call buttons.
    ///   - onPlayRecording / onDownloadRecording: a recording's two buttons. The connected
    ///     screen opens `AVPlayerViewController` and the share sheet.
    public init(
        callLog: ChatCallLog,
        history: CallLogsState = .loading,
        style: CometChatCallLogDetailsStyle = .init(),
        title: String? = nil,
        hideToolbar: Bool = false,
        hideBackButton: Bool = false,
        dateTimeFormatter: (any CometChatDateTimeFormatter)? = nil,
        headerView: ((ChatCallLog) -> AnyView)? = nil,
        onBack: (() -> Void)? = nil,
        onVoiceCallClick: ((ChatCallLog) -> Void)? = nil,
        onVideoCallClick: ((ChatCallLog) -> Void)? = nil,
        onPlayRecording: ((ChatCallRecording) -> Void)? = nil,
        onDownloadRecording: ((ChatCallRecording) -> Void)? = nil,
        onHistoryLoadMore: (() -> Void)? = nil,
        onHistoryRetry: (() -> Void)? = nil
    ) {
        self.init(callLog: callLog, history: history, style: style, title: title,
                  hideToolbar: hideToolbar, hideBackButton: hideBackButton,
                  dateTimeFormatter: dateTimeFormatter, headerView: headerView, onBack: onBack,
                  onVoiceCallClick: onVoiceCallClick, onVideoCallClick: onVideoCallClick,
                  onPlayRecording: onPlayRecording, onDownloadRecording: onDownloadRecording,
                  onHistoryLoadMore: onHistoryLoadMore, onHistoryRetry: onHistoryRetry,
                  initialTab: .participants)
    }

    /// The storybook's entry point: opens on a given tab. The tabs are not public API.
    package init(
        callLog: ChatCallLog,
        history: CallLogsState,
        style: CometChatCallLogDetailsStyle,
        title: String?,
        hideToolbar: Bool,
        hideBackButton: Bool,
        dateTimeFormatter: (any CometChatDateTimeFormatter)?,
        headerView: ((ChatCallLog) -> AnyView)?,
        onBack: (() -> Void)?,
        onVoiceCallClick: ((ChatCallLog) -> Void)?,
        onVideoCallClick: ((ChatCallLog) -> Void)?,
        onPlayRecording: ((ChatCallRecording) -> Void)?,
        onDownloadRecording: ((ChatCallRecording) -> Void)?,
        onHistoryLoadMore: (() -> Void)?,
        onHistoryRetry: (() -> Void)?,
        initialTab: CallLogDetailsTab
    ) {
        self.callLog = callLog; self.history = history; self.style = style; self.title = title
        self.hideToolbar = hideToolbar; self.hideBackButton = hideBackButton
        self.dateTimeFormatter = dateTimeFormatter; self.headerView = headerView; self.onBack = onBack
        self.onVoiceCallClick = onVoiceCallClick; self.onVideoCallClick = onVideoCallClick
        self.onPlayRecording = onPlayRecording; self.onDownloadRecording = onDownloadRecording
        self.onHistoryLoadMore = onHistoryLoadMore; self.onHistoryRetry = onHistoryRetry
        self._selectedTab = State(initialValue: initialTab)
    }

    @Environment(\.cometChatTheme) private var theme
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dismiss) private var dismiss
    @Environment(\.cometChatReferenceDate) private var referenceDate
    @Environment(\.calendar) private var calendar
    @Environment(\.timeZone) private var timeZone
    @Environment(\.locale) private var locale

    var resolved: ResolvedCallLogDetailsStyle {
        ResolvedCallLogDetailsStyle(style, theme: theme, colorScheme: colorScheme)
    }

    /// The bar's title — v5's "Call Detail" unless given.
    var barTitle: String { title ?? CometChatStrings.callLogDetailTitle }

    public var body: some View {
        let s = resolved
        let dateText = dateWriter
        VStack(spacing: 0) {
            Group {
                if let headerView {
                    headerView(callLog)
                } else {
                    CallLogDetailsHeader(log: callLog, style: s,
                                         onVoiceCallClick: onVoiceCallClick, onVideoCallClick: onVideoCallClick)
                }
            }
            // v5's 65-pt row whatever fills the slot — the connected header alone is shorter.
            .frame(maxWidth: .infinity, minHeight: CallLogDetailsHeaderMetrics.height)
            // Page content here, not the screen's chrome: a header in the slot draws v5's flat
            // background, never its bar's Liquid Glass band (WS-07 CLD-14).
            .cometChatRenderPath(.fallback)
            // v5 seats its 60-pt avatar in the 65-pt row: 2.5 above and below, not the header's 5.
            .environment(\.cometChatMessageHeaderVerticalInset,
                         max(0, (CallLogDetailsHeaderMetrics.height - s.headerAvatarSize) / 2))
            // A message header in the slot keeps v5's one row here, not the chat screen's three
            // floating elements: this is page content, not a bar (ENG-57382, decision 4).
            .environment(\.cometChatMessageHeaderRowLayout, true)
            // The slot is the header's container element, `cometchat.callLogDetails.header` as
            // UIKit's header, whatever fills it (E2E-D3). `.contain` keeps the id on the container:
            // an id on a plain Group reaches its children and replaced theirs, so the connected
            // message header and a host's `headerView` keep their own.
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("cometchat.callLogDetails.header")
            .padding(.top, 7)

            CallLogInfoCard(log: callLog, dateText: dateText(callLog), style: s)
                .padding(.top, 20)

            CallLogDetailsTabBar(selection: $selectedTab, style: s)
                .padding(.top, 12)

            TabView(selection: $selectedTab) {
                CallLogParticipantsList(participants: callLog.participants, dateText: dateText(callLog), style: s)
                    .tag(CallLogDetailsTab.participants)
                CallLogRecordingsList(recordings: callLog.recordings,
                                      dateText: { recordingDateText($0, dateText: dateText) },
                                      style: s, onPlay: onPlayRecording, onDownload: onDownloadRecording,
                                      downloading: downloadingRecordings)
                    .tag(CallLogDetailsTab.recording)
                CallLogHistoryList(state: history, dateText: dateText, style: s,
                                   onLoadMore: onHistoryLoadMore, onRetry: onHistoryRetry)
                    .tag(CallLogDetailsTab.history)
            }
            // Paged and swipeable, as v5's collection view is.
            .tabViewStyle(.page(indexDisplayMode: .never))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(s.backgroundColor)
        .navigationTitle(barTitle)
        // v5's large title (`CallLogDetailsVC.swift`:269-270); the bar collapses it to inline in
        // compact height by itself, as v5 does in landscape.
        .navigationBarTitleDisplayMode(Self.titleDisplayMode)
        .toolbar(hideToolbar ? .hidden : .automatic, for: .navigationBar)
        // The Kit draws the back button when it is shown, so `onBack` can replace it; the
        // system's is then hidden, the scaffold's rule.
        .navigationBarBackButtonHidden(true)
        .toolbar {
            if !hideBackButton {
                ToolbarItem(placement: .topBarLeading) {
                    CometChatBackButton(tint: s.navigationBarItemsTintColor) { back() }
                        .accessibilityIdentifier("cometchat.callLogDetails.back")
                }
            }
        }
        .tint(s.navigationBarItemsTintColor)
    }

    /// The bar's title display mode: v5's large title.
    static let titleDisplayMode: NavigationBarItem.TitleDisplayMode = .large

    /// The back button: `onBack`, or dismiss.
    func back() {
        if let onBack { onBack() } else { dismiss() }
    }

    /// Writes a date with this view's environment. Captured once per body.
    private var dateWriter: (ChatCallLog) -> String {
        let formatter = dateTimeFormatter, now = referenceDate ?? Date()
        let calendar = calendar, timeZone = timeZone, locale = locale
        return { log in
            CometChatCallLogs.dateText(for: log, formatter: formatter, now: now, calendar: calendar,
                                       timeZone: timeZone, locale: locale)
        }
    }

    /// A recording's start, written by the same mapper as every call date. Core's
    /// `CallLogsText.date` takes a log, so the recording's start is put on a copy of this one.
    func recordingDateText(_ recording: ChatCallRecording,
                           dateText: (ChatCallLog) -> String) -> String {
        dateText(Self.log(callLog, startingAt: recording.startedAt ?? callLog.initiatedAt))
    }

    static func log(_ log: ChatCallLog, startingAt date: Date) -> ChatCallLog {
        ChatCallLog(sessionID: log.sessionID, initiator: log.initiator, receiver: log.receiver,
                    kind: log.kind, status: log.status, category: log.category,
                    direction: log.direction, initiatedAt: date)
    }
}

/// The header the pure screen draws when it is given none: v5's user info row (:279-298) — a
/// 60-pt avatar 16 from the leading edge, the name, and the call buttons in v5's boxes.
struct CallLogDetailsHeader: View {
    let log: ChatCallLog
    let style: ResolvedCallLogDetailsStyle
    let onVoiceCallClick: ((ChatCallLog) -> Void)?
    let onVideoCallClick: ((ChatCallLog) -> Void)?

    var body: some View {
        HStack(spacing: 12) {
            CometChatAvatar(title: log.counterpart.name, url: log.counterpart.avatarURL,
                            size: style.headerAvatarSize, backgroundColor: style.headerAvatarBackground,
                            textColor: style.headerAvatarTextColor, font: style.headerAvatarFont)
            Text(log.counterpart.name)
                .font(style.headerTitleFont).foregroundStyle(style.headerTitleColor)
                .lineLimit(2)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 8)
            CometChatCallButtons(style: style.callButtonsStyle,
                                 onVoiceCallClick: { _, _ in onVoiceCallClick?(log) },
                                 onVideoCallClick: { _, _ in onVideoCallClick?(log) })
        }
        .padding(.horizontal, 16)
        .frame(maxWidth: .infinity, minHeight: CallLogDetailsHeaderMetrics.height, alignment: .leading)
        .accessibilityElement(children: .contain)
    }
}

/// v5's tab strip (:420-440, 485-510): three equal tabs, 50 pt tall, the label 8 above a 3-pt
/// `primary` bar on the selected one, a 1-pt line under the strip.
struct CallLogDetailsTabBar: View {
    @Binding var selection: CallLogDetailsTab
    let style: ResolvedCallLogDetailsStyle

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                ForEach(CallLogDetailsTab.allCases, id: \.self) { tab in
                    let isSelected = tab == selection
                    Button {
                        selection = tab
                    } label: {
                        VStack(spacing: 8) {
                            Text(tab.title)
                                .font(style.tabTextFont)
                                .foregroundStyle(isSelected ? style.tabSelectedTextColor : style.tabTextColor)
                                .lineLimit(1).minimumScaleFactor(0.7)
                            Rectangle()
                                .fill(isSelected ? style.tabIndicatorColor : .clear)
                                .frame(height: 3)
                        }
                        // 50 tall with the label's 8 on top; the bar sits on the strip's bottom.
                        .frame(maxWidth: .infinity, minHeight: 50, alignment: .bottom)
                        .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(isSelected ? [.isSelected] : [])
                    .accessibilityIdentifier("cometchat.callLogDetails.tab.\(tab)")
                }
            }
            Rectangle().fill(style.tabSeparatorColor).frame(height: 1)
        }
        .accessibilityElement(children: .contain)
    }
}

// MARK: - Previews

#Preview("Call log details — group call, participants") {
    NavigationStack {
        CometChatCallLogDetails(callLog: ChatCallLog.samples[4],
                                history: .populated(Array(ChatCallLog.samples.prefix(3)), hasMore: false))
    }
    .cometChatReferenceDate(ChatCallLog.sampleNow)
}

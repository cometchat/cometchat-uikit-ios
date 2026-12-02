import SwiftUI

// The History tab: the calls with this log's counterpart, as v5's `CallHistoyTVC` draws them
// — a 24-pt direction icon 20 from the leading edge, 12 to the direction and the date, the
// duration 16 from the trailing edge, 65 pt a row (:79-87). Unlike v5's sample, it pages: the
// Groups 1-pt sentinel asks for more, the 44-pt footer spins while it comes.

struct CallLogHistoryList: View {
    let state: CallLogsState
    let dateText: (ChatCallLog) -> String
    let style: ResolvedCallLogDetailsStyle
    let onLoadMore: (() -> Void)?
    let onRetry: (() -> Void)?

    /// Non-nil whenever the list is showing — populated and paginating share one branch, so
    /// the next page never rebuilds the list (traps.md).
    var listRenderState: (logs: [ChatCallLog], showLoadMore: Bool, paginating: Bool)? {
        switch state {
        case .populated(let logs, let hasMore): (logs, hasMore, false)
        case .paginating(let logs):             (logs, true, true)
        case .loading, .empty, .error:          nil
        }
    }

    var body: some View {
        if let render = listRenderState {
            List {
                ForEach(render.logs) { log in
                    CallLogHistoryRow(log: log, dateText: dateText(log), style: style)
                        .listRowInsets(EdgeInsets())
                        .listRowSeparator(.hidden)
                        .listRowBackground(Color.clear)
                }
                if render.paginating {
                    ProgressView().frame(maxWidth: .infinity).frame(height: CometChatCallLogs.footerHeight)
                        .listRowInsets(EdgeInsets()).listRowSeparator(.hidden)
                        .listRowBackground(Color.clear)
                        .accessibilityLabel(CometChatStrings.loadingMore)
                        .accessibilityIdentifier("cometchat.callLogDetails.history.pagingFooter")
                } else if render.showLoadMore {
                    Color.clear.frame(height: 1)
                        .listRowInsets(EdgeInsets()).listRowSeparator(.hidden)
                        .listRowBackground(Color.clear)
                        .onAppear { onLoadMore?() }
                }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .environment(\.defaultMinListRowHeight, 0)
            .accessibilityIdentifier("cometchat.callLogDetails.history")
        } else {
            switch state {
            case .loading:
                ProgressView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .accessibilityLabel(CometChatStrings.a11yLoadingCallLogs)
                    .accessibilityIdentifier("cometchat.callLogDetails.history.loading")
            case .empty:
                GroupsStateView(title: CometChatStrings.callLogsEmptyTitle,
                                subtitle: CometChatStrings.callLogsEmptySubtitle,
                                style: style.emptyState,
                                symbolSize: CallLogsStateMetrics.phoneSymbolSize)
                    .accessibilityIdentifier("cometchat.callLogDetails.history.empty")
            case .error:
                GroupsStateView(title: CometChatStrings.callLogsErrorTitle,
                                subtitle: CometChatStrings.callLogsErrorSubtitle,
                                style: style.errorState, retry: (style.retry, { onRetry?() }))
                    .accessibilityIdentifier("cometchat.callLogDetails.history.error")
            case .populated, .paginating:
                EmptyView()
            }
        }
    }
}

struct CallLogHistoryRow: View {
    let log: ChatCallLog
    let dateText: String
    let style: ResolvedCallLogDetailsStyle

    var body: some View {
        HStack(spacing: 12) {
            CallLogDirectionGlyph(direction: log.direction, style: style, box: 24)
            VStack(alignment: .leading, spacing: 4) {
                Text(CallLogsText.direction(log.direction))
                    .font(style.rowTitleFont).foregroundStyle(style.rowTitleColor)
                Text(dateText)
                    .font(style.rowSubtitleFont).foregroundStyle(style.rowSubtitleColor)
            }
            Spacer(minLength: 8)
            // A call that never connected: v5's "----" in `textTertiary` (`CallLogHistoryVC.swift`).
            Text(CallLogsText.historyDuration(seconds: log.durationSeconds))
                .font(style.rowDurationFont)
                .foregroundStyle(CallLogsText.hasDuration(seconds: log.durationSeconds)
                                 ? style.rowDurationColor : style.rowDurationEmptyColor)
        }
        .padding(EdgeInsets(top: 8, leading: 20, bottom: 8, trailing: 16))
        .frame(maxWidth: .infinity, minHeight: CallLogDetailsHistoryMetrics.rowHeight, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

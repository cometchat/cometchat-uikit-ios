import SwiftUI

// The Recording tab: v5's `CallLogRecordingsVC` and `CallRecordingTVC` — the recording's id,
// its start date, then a 24-pt play and a 24-pt download in `iconTintHighlight`, 24 apart, 20
// from each edge. Play and download are callbacks: the connected screen opens the player and
// the share sheet. With no recordings, v5's empty state: `phone.fill`, "No Call Recordings",
// "Record a call to see call recordings listed here."

struct CallLogRecordingsList: View {
    let recordings: [ChatCallRecording]
    let dateText: (ChatCallRecording) -> String
    let style: ResolvedCallLogDetailsStyle
    let onPlay: ((ChatCallRecording) -> Void)?
    let onDownload: ((ChatCallRecording) -> Void)?
    /// The recordings, by id, whose download is running.
    var downloading: Set<String> = []

    var body: some View {
        if recordings.isEmpty {
            GroupsStateView(title: CometChatStrings.callLogNoRecordingsTitle,
                            subtitle: CometChatStrings.callLogNoRecordingsSubtitle,
                            style: style.emptyState,
                            symbolSize: CallLogsStateMetrics.phoneSymbolSize)
                .accessibilityIdentifier("cometchat.callLogDetails.noRecordings")
        } else {
            List {
                ForEach(recordings) { recording in
                    CallLogRecordingRow(recording: recording, dateText: dateText(recording), style: style,
                                        onPlay: onPlay, onDownload: onDownload,
                                        isDownloading: downloading.contains(recording.id))
                        .listRowInsets(EdgeInsets())
                        .listRowSeparator(.hidden)
                        .listRowBackground(Color.clear)
                }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .environment(\.defaultMinListRowHeight, 0)
            .accessibilityIdentifier("cometchat.callLogDetails.recordings")
        }
    }
}

struct CallLogRecordingRow: View {
    let recording: ChatCallRecording
    let dateText: String
    let style: ResolvedCallLogDetailsStyle
    let onPlay: ((ChatCallRecording) -> Void)?
    let onDownload: ((ChatCallRecording) -> Void)?
    /// v5 swaps the download button for a spinner while the download runs
    /// (`CallRecordingTVC.swift` `configure(with:)`).
    var isDownloading = false

    /// v5 sets unconfigured symbols on 24-pt buttons, which draws them at their natural 17 pt.
    static let actionGlyphPointSize: CGFloat = 17

    var body: some View {
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 4) {
                Text(recording.id)
                    .font(style.rowTitleFont).foregroundStyle(style.rowTitleColor)
                Text(dateText)
                    .font(style.recordingDateFont).foregroundStyle(style.rowSubtitleColor)
            }
            .accessibilityElement(children: .combine)
            Spacer(minLength: 8)
            HStack(spacing: 24) {
                action("play", label: CometChatStrings.a11yPlayRecording, id: "play") { play() }
                // One view for the spinner and the button, so the share sheet that follows the
                // download hangs on the same place whichever is showing.
                ZStack {
                    if isDownloading {
                        ProgressView()
                            .tint(style.recordingActionTint)
                            .frame(width: 24, height: 24)
                            .accessibilityIdentifier("cometchat.callLogDetails.recording.downloading")
                    } else {
                        action("arrow.down.circle", label: CometChatStrings.downloadAccessibility, id: "download") {
                            download()
                        }
                    }
                }
                .cometChatShareSource(CometChatShareSource.recording(recording.id))
            }
        }
        .padding(EdgeInsets(top: 8, leading: 20, bottom: 8, trailing: 20))
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .contain)
    }

    /// What the two buttons do — each `Button` calls exactly one of these.
    func play() { onPlay?(recording) }
    func download() { onDownload?(recording) }

    private func action(_ symbol: String, label: String, id: String,
                        _ perform: @escaping () -> Void) -> some View {
        Button(action: perform) {
            Image(systemName: symbol)
                .font(.system(size: Self.actionGlyphPointSize))
                .foregroundStyle(style.recordingActionTint)
                .frame(width: 24, height: 24)
        }
        .buttonStyle(.plain)
        .cometChatMinimumHitArea()
        .accessibilityLabel(label)
        .accessibilityIdentifier("cometchat.callLogDetails.recording.\(id)")
    }
}

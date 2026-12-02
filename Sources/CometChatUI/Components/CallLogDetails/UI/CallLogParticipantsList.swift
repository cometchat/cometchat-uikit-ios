import SwiftUI

// The Participants tab: v5's `CallLogParticipantsVC` (:50-82) — a 48-pt avatar, the name, the
// call's date under it, and the participant's time in the call at the trailing edge. The
// participants come from the log itself; nothing is fetched.

struct CallLogParticipantsList: View {
    let participants: [ChatCallParticipant]
    /// The call's date — v5 shows it on every participant's row.
    let dateText: String
    let style: ResolvedCallLogDetailsStyle

    var body: some View {
        List {
            ForEach(participants) { participant in
                CallLogParticipantRow(participant: participant, dateText: dateText, style: style)
                    .listRowInsets(EdgeInsets())
                    .listRowSeparator(.hidden)
                    .listRowBackground(Color.clear)
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .environment(\.defaultMinListRowHeight, 0)
        .accessibilityIdentifier("cometchat.callLogDetails.participants")
    }
}

struct CallLogParticipantRow: View {
    let participant: ChatCallParticipant
    let dateText: String
    let style: ResolvedCallLogDetailsStyle

    var body: some View {
        HStack(spacing: 12) {
            CometChatAvatar(title: participant.name, url: participant.avatarURL, size: style.rowAvatarSize,
                            backgroundColor: style.rowAvatarBackground, textColor: style.rowAvatarTextColor,
                            font: style.rowAvatarFont)
            VStack(alignment: .leading, spacing: 5) {
                Text(participant.name)
                    .font(style.rowTitleFont).foregroundStyle(style.rowTitleColor)
                Text(dateText)
                    .font(style.rowSubtitleFont).foregroundStyle(style.rowSubtitleColor)
            }
            Spacer(minLength: 8)
            // A participant who never connected: v5's "0s" in `textTertiary`
            // (`CallLogParticipantsVC.swift`:76-81).
            Text(CallLogsText.detailsDuration(seconds: participant.durationSeconds))
                .font(style.rowDurationFont)
                .foregroundStyle(CallLogsText.hasDuration(seconds: participant.durationSeconds)
                                 ? style.rowDurationColor : style.rowDurationEmptyColor)
        }
        .padding(EdgeInsets(top: 12, leading: 16, bottom: 12, trailing: 16))
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

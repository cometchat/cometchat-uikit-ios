import SwiftUI

// The details screen's call card: v5's `currentCallDetailView` (CallLogDetailsVC.swift:95-140,
// 300-327) — 72 pt on `background3`, radius 4, 10 in from each side; a 24-pt direction icon
// 20 from the leading edge, 12 to the direction and the date (4 apart), the duration 16 from
// the trailing edge. Every word comes from `CallLogsText`.

struct CallLogInfoCard: View {
    let log: ChatCallLog
    let dateText: String
    let style: ResolvedCallLogDetailsStyle

    var body: some View {
        HStack(spacing: 12) {
            CallLogDirectionGlyph(direction: log.direction, style: style, box: 24)
            VStack(alignment: .leading, spacing: 4) {
                Text(CallLogsText.direction(log.direction))
                    .font(style.infoCardTitleFont).foregroundStyle(style.infoCardTitleColor)
                Text(dateText)
                    .font(style.infoCardDateFont).foregroundStyle(style.infoCardDateColor)
            }
            Spacer(minLength: 8)
            // v5 writes "0s" for a call that never connected (`CallLogDetailsVC.swift`:331).
            Text(CallLogsText.detailsDuration(seconds: log.durationSeconds))
                .font(style.infoCardDurationFont).foregroundStyle(style.infoCardDurationColor)
                .accessibilityIdentifier("cometchat.callLogDetails.duration")
        }
        .padding(EdgeInsets(top: 8, leading: 20, bottom: 12, trailing: 16))
        .frame(maxWidth: .infinity, minHeight: 72)
        .background(RoundedRectangle(cornerRadius: style.infoCardCornerRadius)
            .fill(style.infoCardBackgroundColor))
        .padding(.horizontal, 10)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("cometchat.callLogDetails.infoCard")
    }
}

/// A direction icon at a box size — 24 on the card and in History. The arrows are SF Symbols,
/// whose natural box at 17 pt is 17 × 15, so a 24-pt box fits them at 24 pt; the missed icon is
/// art and fills the box.
struct CallLogDirectionGlyph: View {
    let direction: ChatCallDirection
    let style: ResolvedCallLogDetailsStyle
    let box: CGFloat

    var body: some View {
        Group {
            switch direction {
            case .incoming:
                CallLogGlyph(image: style.incomingCallIcon, isSymbol: style.incomingIconIsSymbol,
                             tint: style.incomingCallIconTint, box: box, pointSize: box)
            case .outgoing:
                CallLogGlyph(image: style.outgoingCallIcon, isSymbol: style.outgoingIconIsSymbol,
                             tint: style.outgoingCallIconTint, box: box, pointSize: box)
            case .missed:
                CallLogGlyph(image: style.missedCallIcon, isSymbol: style.missedIconIsSymbol,
                             tint: style.missedCallIconTint, box: box, pointSize: box)
            }
        }
        .flipsForRightToLeftLayoutDirection(true)
    }
}

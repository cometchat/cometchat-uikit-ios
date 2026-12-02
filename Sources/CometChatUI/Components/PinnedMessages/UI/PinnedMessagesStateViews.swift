import SwiftUI
import CometChatCore

// The pinned-messages screen's loading state. The empty and error states are the groups list's
// `GroupsStateView` — iOS v5's `StateView`, which v5's pinned panel uses too — with this
// screen's art and copy.

/// v5's `PinnedMessagesShimmerView` (ruling D2): ten rows, each a 32-pt disc and a 44-pt bubble
/// block whose width cycles 190, 140, 230, 165; 8 above and below, 16 leading, 8 between
/// (`PinnedMessagesShimmerView.swift`:11–70). Android's Kotlin screen shows nothing (ledger PM1).
struct PinnedMessagesShimmer: View {
    let surface: Color
    static let rowCount = 10
    static let widths: [CGFloat] = [190, 140, 230, 165]

    var body: some View {
        VStack(spacing: 0) {
            ForEach(0..<Self.rowCount, id: \.self) { index in
                HStack(alignment: .top, spacing: 8) {
                    Circle().fill(surface).frame(width: 32, height: 32)
                    RoundedRectangle(cornerRadius: 12).fill(surface)
                        .frame(width: Self.widths[index % Self.widths.count], height: 44)
                    Spacer(minLength: 0)
                }
                .padding(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16))
            }
        }
        // As the groups shimmer: the zero minimum keeps the overflow from centring under the bar.
        .frame(minWidth: 0, maxWidth: .infinity, minHeight: 0, maxHeight: .infinity, alignment: .top)
        .clipped()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(CometChatStrings.pinnedMessagesTitle)
        .accessibilityIdentifier("cometchat.pinnedMessages.shimmer")
    }
}

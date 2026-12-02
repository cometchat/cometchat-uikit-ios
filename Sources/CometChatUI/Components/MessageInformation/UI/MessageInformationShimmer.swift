import SwiftUI
import CometChatCore

/// The loading rows below the bubble — the Kotlin toolkit's count, thirty
/// (`CometChatMessageInformation.kt:147`; MI11), in v5's list-shimmer row (batch plan §6.1 C5;
/// MI-D3; v5 drew nothing here, so its nearest sibling governs): a 40 pt disc, a 160 × 22 bar and
/// an 80 × 12 bar, at the row's 12 / 16 margins — the groups list's shimmer row.
struct MessageInformationShimmer: View {
    let surface: Color

    var body: some View {
        VStack(spacing: 0) {
            ForEach(0..<MessageInformationMetrics.shimmerRows, id: \.self) { _ in
                HStack(spacing: MessageInformationMetrics.avatarGap) {
                    Circle().fill(surface)
                        .frame(width: MessageInformationMetrics.avatarSize, height: MessageInformationMetrics.avatarSize)
                    VStack(alignment: .leading, spacing: MessageInformationMetrics.titleGap) {
                        RoundedRectangle(cornerRadius: 11).fill(surface).frame(width: 160, height: 22)
                        RoundedRectangle(cornerRadius: 6).fill(surface).frame(width: 80, height: 12)
                    }
                    Spacer(minLength: 0)
                }
                .padding(.vertical, MessageInformationMetrics.rowVertical)
                .padding(.horizontal, MessageInformationMetrics.rowHorizontal)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityHidden(true)
        .accessibilityIdentifier("cometchat.messageInformation.shimmer")
    }
}

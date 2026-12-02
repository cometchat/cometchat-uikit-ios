import SwiftUI

// The call log's three non-list states, with iOS v5's metrics (gaps.md CX10).
//
// The shared `StateView` and `ShimmerList` draw a different look — a 40-pt symbol, eight
// rows of 140 / 210 bars — and take no metrics, so this list draws its own, as the groups
// list does. The empty and error screens are v5's `StateView`, which `GroupsStateView`
// already draws (the members list reuses it too); only the shimmer is the call log's own.

/// v5's `CometChatCallLogShimmer`: thirty rows, each a 48-pt disc, a 160 × 22 bar (radius 11)
/// and an 80 × 12 bar (radius 6) eight apart, and a 32 × 32 tail (radius 8)
/// (`CometChatCallLogShimmer.swift`:31-64), with v5's sweep: the band crosses every block every
/// 0.9 s (`CometChatShimmer.swift`:24-30); still under Reduce Motion, as the Kit's other sweeps.
struct CallLogsShimmer: View {
    let surface: Color
    var highlight: Color
    static let rowCount = 30

    var body: some View {
        MessageListAIShimmer(base: surface, highlight: highlight) { fill in
            VStack(spacing: 0) {
                ForEach(0..<Self.rowCount, id: \.self) { _ in
                    HStack(spacing: 12) {
                        Circle().fill(fill).frame(width: 48, height: 48)
                        VStack(alignment: .leading, spacing: 8) {
                            RoundedRectangle(cornerRadius: 11).fill(fill).frame(width: 160, height: 22)
                            RoundedRectangle(cornerRadius: 6).fill(fill).frame(width: 80, height: 12)
                        }
                        Spacer(minLength: 0)
                        RoundedRectangle(cornerRadius: 8).fill(fill).frame(width: 32, height: 32)
                    }
                    .padding(EdgeInsets(top: 12, leading: 16, bottom: 12, trailing: 16))
                }
            }
        }
        // Thirty rows are taller than any phone; the screen shows as many as fit. The zero
        // minimum is load-bearing (the groups shimmer's trap): without it the frame is as tall
        // as the rows and the scaffold centres the overflow, half of it under the title.
        .frame(minWidth: 0, maxWidth: .infinity, minHeight: 0, maxHeight: .infinity, alignment: .top)
        .clipped()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(CometChatStrings.a11yLoadingCallLogs)
        .accessibilityIdentifier(CallLogsAccessibilityID.shimmer)
    }
}

/// The point size `phone.fill` is drawn at in v5's 120-pt aspect-fit image view: the symbol's
/// 20 × 18 natural box at 17 pt, scaled to 120 wide. Computed from the symbol's proportions
/// (traps.md: each symbol needs its own size); the UIKit toolkit's parity test measures it.
enum CallLogsStateMetrics {
    static let phoneSymbolSize: CGFloat = 102
}


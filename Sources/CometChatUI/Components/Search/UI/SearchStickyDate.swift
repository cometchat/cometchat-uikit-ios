import SwiftUI
import CometChatCore

// The sticky day header over the message results — plan §7 D2, glass.md SG10.
//
// BUILT BECAUSE ANDROID'S VIEW TOOLKIT HAS IT. Compose does not have them at all and v5 has no
// equivalent, so "appearance follows v5" has nothing to say here; behaviour follows the Kotlin
// View toolkit, and v5 having no counterpart is not a reason to drop behaviour Android ships.
//
// Their shape has no v5 reference, so it is derived from the Message List's sticky date pill,
// which both toolkits already draw — reused rather than redrawn, so the two cannot drift.
//
// GLASS, FLOATING OVER THE ROWS (Ashfaq, 2026-10-07: "if I dont like that we can change it
// later"). Chrome, not content: it does not push the rows, it floats above them, exactly as the
// Message List's does. Explicitly revisitable now that it can be seen against real results.

/// Which day the rows under the header belong to.
enum SearchStickyDate {

    /// The day of the first message row at or below the top of the list.
    ///
    /// **Grouped by `sentAt` while the row underneath renders `updatedAt`** — register S10,
    /// copied from Android. An edited hit therefore sits under a header from another day, and
    /// both halves are pinned: this function groups by `sentAt`, and the row's own date comes
    /// from the mapper off `updatedAt`.
    ///
    /// `nil` until a message row has reached the chrome: Android's headers are decorations
    /// *inside* the messages list, so while the Chats section is what sits under the bar there is
    /// no header at all. The first version fell back to the first message's day, and the pill
    /// floated over the "Chats" header on first paint.
    static func day(of entries: [SearchMessageEntry], topID: MessageID?,
                    calendar: Calendar = .current) -> Date? {
        guard let topID, let entry = entries.first(where: { $0.id == topID }) else { return nil }
        return calendar.startOfDay(for: entry.message.sentAt)
    }

    /// The results' coordinate space, shared by the chrome probe and the row probes so the two
    /// measure against the same origin.
    static let space = "cometchat.search.results"

    /// Whether two entries belong to different days — what an inline separator would key on.
    static func startsNewDay(_ entry: SearchMessageEntry, after previous: SearchMessageEntry?,
                             calendar: Calendar = .current) -> Bool {
        guard let previous else { return true }
        return !calendar.isDate(previous.message.sentAt,
                                inSameDayAs: entry.message.sentAt)
    }
}

/// The floating header itself.
struct SearchStickyDateHeader: View {
    let day: Date?
    let style: ResolvedDateSeparatorStyle
    /// `GlassRendering`'s answer, passed in rather than re-derived — one gate, read once per body.
    var material = false

    var body: some View {
        if let day {
            DateSeparatorView(label: RelativeDateFormatter.string(for: day),
                              style: style,
                              accessibilityText: CometChatStrings
                                  .stickyDateAccessibilityLabel(
                                      RelativeDateFormatter.string(for: day)),
                              material: material)
                // It floats: it must never take a tap meant for the row beneath it.
                .allowsHitTesting(false)
                .accessibilityIdentifier("cometchat.search.stickyDate")
        }
    }
}


/// Which message row is currently at the top of the list.
///
/// ONE `@Observable` model, read only where the header is drawn. Not per-row `@State`: setting a
/// row's own state from a scroll callback intermittently hung iOS 26.5's main thread, and the
/// fix recorded then was to move scroll-derived state into a single model.
@Observable
final class SearchStickyDateModel {
    /// The message row whose day the header shows: the one furthest down the list whose top edge
    /// has passed the chrome's bottom. `nil` while no message row has reached it.
    private(set) var topID: MessageID?

    /// Where the chrome ends, in `SearchStickyDate.space` — the line the header is drawn on.
    @ObservationIgnored private var chromeBottom: CGFloat = 0
    /// The top edge of every message row SwiftUI currently has built, in the same space.
    @ObservationIgnored private var tops: [MessageID: CGFloat] = [:]

    func reportChromeBottom(_ y: CGFloat) {
        chromeBottom = y
        recompute()
    }

    func report(_ id: MessageID, top: CGFloat) {
        tops[id] = top
        recompute()
    }

    func forget(_ id: MessageID) {
        tops[id] = nil
        recompute()
    }

    /// **Guarded.** `@Observable` notifies on every set, even of an equal value, and a scroll
    /// callback that lands on the same answer sixty times a second would otherwise invalidate
    /// every reader sixty times a second.
    private func recompute() {
        let next = tops.filter { $0.value <= chromeBottom + 0.5 }
            .max { $0.value < $1.value }?.key
        guard topID != next else { return }
        topID = next
    }
}

/// Reports a message row's top edge to the model, and withdraws it when the row goes.
///
/// Attached to message rows only — the Chats section has no day header, so probing its rows would
/// cost geometry reads for nothing.
struct SearchStickyDateProbe: ViewModifier {
    /// `nil` on a conversation row — the Chats section has no day header, so probing its rows
    /// would cost a geometry read for nothing.
    let messageID: MessageID?
    let model: SearchStickyDateModel

    func body(content: Content) -> some View {
        if let messageID {
            content
                // Measured in the results' own named space, against the chrome line measured in
                // the same space — never against the `.scrollView` origin, which starts in a
                // different place on 18.2 than on 26.5.
                .onGeometryChange(for: CGFloat.self) { proxy in
                    proxy.frame(in: .named(SearchStickyDate.space)).minY
                } action: { top in
                    model.report(messageID, top: top)
                }
                .onDisappear { model.forget(messageID) }
        } else {
            content
        }
    }
}

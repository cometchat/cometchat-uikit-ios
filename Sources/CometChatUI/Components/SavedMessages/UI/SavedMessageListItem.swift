import SwiftUI
import CometChatCore

/// One Saved Messages row — standalone (SM-D13), with v5's metrics: 72 pt, 16 × 12 insets, a
/// 48-pt avatar, 12 to the text, 5 between title and subtitle, the date top-pinned
/// (savedmessages/CometChatUI.md §1.2). It reuses the Conversations row's sub-views — the token
/// avatar, the type glyph, the subtitle's prefix · glyph · text order — not its body.
///
/// The trailing swipe "Unsave" is the **only** unsave trigger (SM-D4, §6.1 A13): attached only
/// when `onUnsave` is set (an empty swipe block still takes the swipe — traps.md), never a
/// context menu, never a long press (Android's popup, U6, is not copied). It only asks: the row
/// leaves when the confirmed unsave runs — v5's `completion(false)`.
public struct SavedMessageListItem: View {
    private let item: SavedMessageItem
    private let sparseStyle: SavedMessageListItemStyle
    private let providedStyle: ResolvedSavedMessageListItemStyle?
    private let textFormatters: [any CometChatTextFormatter]
    private let dateText: ((Date) -> String)?
    private let onTap: (() -> Void)?
    private let onUnsave: ((SavedMessageItem) -> Void)?
    private let unsaveIcon: Image?
    private let unsaveTint: Color?
    private let leadingView: ((SavedMessageItem) -> AnyView)?
    private let titleView: ((SavedMessageItem) -> AnyView)?
    private let subtitleView: ((SavedMessageItem) -> AnyView)?
    private let trailingView: ((SavedMessageItem) -> AnyView)?

    /// - Parameters:
    ///   - textFormatters: the preview's chain — carried as the Conversations row carries it;
    ///     the preview text is the mapper's (markdown flattened).
    ///   - dateText: the stamp's wording; `nil` is the Kit's relative default (today a time,
    ///     "Yesterday", a weekday, a date).
    ///   - onUnsave: raised by the trailing swipe; `nil` removes the swipe.
    ///   - unsaveIcon / unsaveTint: the swipe's glyph (`bookmark-add`) and fill (`error`).
    public init(item: SavedMessageItem,
                style: SavedMessageListItemStyle = .init(),
                textFormatters: [any CometChatTextFormatter] = [],
                dateText: ((Date) -> String)? = nil,
                onTap: (() -> Void)? = nil,
                onUnsave: ((SavedMessageItem) -> Void)? = nil,
                unsaveIcon: Image? = nil,
                unsaveTint: Color? = nil,
                leadingView: ((SavedMessageItem) -> AnyView)? = nil,
                titleView: ((SavedMessageItem) -> AnyView)? = nil,
                subtitleView: ((SavedMessageItem) -> AnyView)? = nil,
                trailingView: ((SavedMessageItem) -> AnyView)? = nil) {
        self.init(item: item, sparseStyle: style, resolved: nil, textFormatters: textFormatters,
                  dateText: dateText, onTap: onTap, onUnsave: onUnsave, unsaveIcon: unsaveIcon,
                  unsaveTint: unsaveTint, leadingView: leadingView, titleView: titleView,
                  subtitleView: subtitleView, trailingView: trailingView)
    }

    init(item: SavedMessageItem, sparseStyle: SavedMessageListItemStyle,
         resolved: ResolvedSavedMessageListItemStyle?, textFormatters: [any CometChatTextFormatter],
         dateText: ((Date) -> String)?, onTap: (() -> Void)?, onUnsave: ((SavedMessageItem) -> Void)?,
         unsaveIcon: Image?, unsaveTint: Color?,
         leadingView: ((SavedMessageItem) -> AnyView)?, titleView: ((SavedMessageItem) -> AnyView)?,
         subtitleView: ((SavedMessageItem) -> AnyView)?, trailingView: ((SavedMessageItem) -> AnyView)?) {
        self.item = item; self.sparseStyle = sparseStyle; self.providedStyle = resolved
        self.textFormatters = textFormatters; self.dateText = dateText
        self.onTap = onTap; self.onUnsave = onUnsave
        self.unsaveIcon = unsaveIcon; self.unsaveTint = unsaveTint
        self.leadingView = leadingView; self.titleView = titleView
        self.subtitleView = subtitleView; self.trailingView = trailingView
    }

    @Environment(\.cometChatTheme) private var theme
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.cometChatSavedMessagesNow) private var pinnedNow

    private var style: ResolvedSavedMessageListItemStyle {
        providedStyle ?? ResolvedSavedMessageListItemStyle(sparseStyle, theme: theme, colorScheme: colorScheme)
    }

    /// 72 pt at the default size — v5's row (snapshot `:3`); grows with Dynamic Type.
    @ScaledMetric(relativeTo: .body) private var rowMinHeight: CGFloat = 72

    public var body: some View {
        let s = style
        Button { onTap?() } label: {
            HStack(alignment: .center, spacing: 12) {                          // V5LI :29
                leading(s)
                VStack(alignment: .leading, spacing: 5) {                      // V5LI :93
                    if let titleView { titleView(item) } else {
                        Text(item.sourceTitle).font(s.titleFont).foregroundStyle(s.titleColor)
                            .lineLimit(1)
                    }
                    if let subtitleView { subtitleView(item) } else { subtitle(s) }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                trailing(s)
            }
            // The date is top-pinned (v5's tail, snapshot `:19-22`) while the avatar and the text
            // centre: it is drawn over the row's top-trailing corner, and a hidden copy in the
            // stack keeps its width — a spacer under it would make the row as tall as offered.
            .overlay(alignment: .topTrailing) {
                if trailingView == nil, let text = dateString {
                    Text(text).font(s.dateFont).foregroundStyle(s.dateColor).lineLimit(1).fixedSize()
                }
            }
            .padding(.horizontal, 16).padding(.vertical, 12)                   // V5LI :109-114
            .frame(minHeight: rowMinHeight)
            .background(s.backgroundColor)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        // One element: the source, then the preview and the date as its value.
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(item.sourceTitle)
        .accessibilityValue(accessibilityValue)
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier("cometchat.savedMessages.row.\(item.id)")
        .modifier(SavedMessageUnsaveSwipe(item: item, onUnsave: onUnsave,
                                          icon: unsaveIcon ?? Image(.bookmarkAdd),
                                          tint: unsaveTint ?? theme.colors(for: colorScheme).error))
    }

    @ViewBuilder private func leading(_ s: ResolvedSavedMessageListItemStyle) -> some View {
        if let leadingView {
            leadingView(item)
        } else {
            CometChatAvatar(title: item.sourceTitle, url: item.sourceAvatarURL, size: s.avatarSize,
                            backgroundColor: s.avatarBackground, textColor: s.avatarTextColor, font: s.avatarFont)
        }
    }

    /// The Conversations row's subtitle, element for element — bold prefix, glyph, text — minus
    /// the receipt (`ConversationListItem.swift:285-321`).
    private func subtitle(_ s: ResolvedSavedMessageListItemStyle) -> some View {
        let p = item.preview
        return HStack(spacing: 4) {
            if let prefix = p.senderPrefix, !prefix.isEmpty {
                Text(CometChatStrings.senderPrefix(prefix))
                    .font(s.subtitleFont.bold())
                    .foregroundStyle(s.subtitleColor)
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
            }
            if let glyph = p.messageType {
                MessageTypeGlyph(type: glyph, tint: s.messageTypeIconTint)
            }
            Text(p.text)
                .font(s.subtitleFont)
                .foregroundStyle(s.subtitleColor)
                .italic(p.isDeleted)
                .lineLimit(1)
        }
    }

    /// The date's room in the stack (drawn by the overlay); nothing when `sentAt` is 0 — Kotlin
    /// hides it.
    @ViewBuilder private func trailing(_ s: ResolvedSavedMessageListItemStyle) -> some View {
        if let trailingView {
            trailingView(item)
        } else if let text = dateString {
            Text(text).font(s.dateFont).lineLimit(1).fixedSize().hidden()
        }
    }

    var dateString: String? {
        guard let sentAt = item.sentAt else { return nil }
        if let dateText { return dateText(sentAt) }
        return RelativeDateFormatter.string(for: sentAt, relativeTo: pinnedNow ?? Date())
    }

    /// The preview as one sentence, then the date — `previewText`'s rule
    /// (`ConversationListItem.swift:325-328`).
    var accessibilityValue: String {
        let p = item.preview
        var parts: [String] = []
        if let prefix = p.senderPrefix, !prefix.isEmpty {
            parts.append(CometChatStrings.senderPrefix(prefix) + p.text)
        } else {
            parts.append(p.text)
        }
        if let dateString { parts.append(dateString) }
        return parts.joined(separator: ", ")
    }

    /// Whether the row carries the swipe — a test seam.
    var hasUnsaveSwipe: Bool { onUnsave != nil }
}

/// The trailing swipe "Unsave", when there is an action (traps.md: an empty `.swipeActions`
/// block still takes the swipe). No `role: .destructive`: it only asks; the row leaves when the
/// confirmed unsave runs. The shape of the members row's swipe.
struct SavedMessageUnsaveSwipe: ViewModifier {
    let item: SavedMessageItem
    let onUnsave: ((SavedMessageItem) -> Void)?
    let icon: Image
    let tint: Color

    func body(content: Content) -> some View {
        if let onUnsave {
            content.swipeActions(edge: .trailing, allowsFullSwipe: false) {
                Button { onUnsave(item) } label: {
                    Label { Text(CometChatStrings.optionUnsave) } icon: { icon }
                }
                .symbolVariant(.none)
                .tint(tint)
                .accessibilityLabel(CometChatStrings.optionUnsave)
                .accessibilityIdentifier("cometchat.savedMessages.unsave")
            }
        } else {
            content
        }
    }
}

// MARK: - Previews

#Preview("Saved rows") {
    List {
        ForEach(SavedMessageItem.samples) { item in
            SavedMessageListItem(item: item, onUnsave: { _ in })
                .listRowInsets(EdgeInsets())
        }
    }
    .listStyle(.plain)
    .environment(\.cometChatSavedMessagesNow, SavedMessageItem.sampleNow)
}

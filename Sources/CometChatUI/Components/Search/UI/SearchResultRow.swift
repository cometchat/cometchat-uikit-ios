import SwiftUI
import CometChatCore

/// One search result row, whichever kind — CometChatUI.md §1.2.
///
/// **The row never switches on `messageType`.** It switches on the `SearchMessageEntry` case the
/// mapper already decided, so the URL regex and the action/card/unsupported fallbacks exist once,
/// in Core, and the two toolkits cannot classify a hit differently.
///
/// It also decides no text. Titles, subtitles, media count labels and dates arrive on
/// ``SearchRowText``; the row composes the `"<Sender>: "` separator around a bare name and paints
/// the keyword, and that is the whole of its vocabulary (plan §7a D27).
public struct SearchResultRow: View {

    /// What a row is. `.conversation` for the Chats section, `.message` for the Messages
    /// section — the two adapters Android has, as one value.
    public enum Content: Identifiable, Equatable, Sendable {
        case conversation(ChatConversation)
        case message(SearchMessageEntry)

        public var id: String {
            switch self {
            case let .conversation(conversation): "c-\(conversation.id)"
            case let .message(entry): "m-\(entry.id)"
            }
        }
    }

    private let content: Content
    private let keyword: String
    private let style: CometChatSearchStyle
    private let hideUserStatus: Bool
    private let hideGroupType: Bool
    private let dateText: (Date) -> String
    private let conversationLeadingView: ((ChatConversation) -> AnyView)?
    private let conversationTitleView: ((ChatConversation) -> AnyView)?
    private let conversationSubtitleView: ((ChatConversation) -> AnyView)?
    private let conversationTrailingView: ((ChatConversation) -> AnyView)?

    /// The four conversation **section** slots are additive with defaults, so every existing call
    /// site keeps compiling — deleting or reordering a public initialiser parameter is a source
    /// break for every integrator. Message rows have no sub-slots in either source, so the
    /// whole-row ones are the screen's business and never reach here.
    public init(content: Content, keyword: String = "",
                style: CometChatSearchStyle = .init(),
                hideUserStatus: Bool = false, hideGroupType: Bool = false,
                dateText: @escaping (Date) -> String = {
                    ConversationDateText.string(for: $0)
                },
                conversationLeadingView: ((ChatConversation) -> AnyView)? = nil,
                conversationTitleView: ((ChatConversation) -> AnyView)? = nil,
                conversationSubtitleView: ((ChatConversation) -> AnyView)? = nil,
                conversationTrailingView: ((ChatConversation) -> AnyView)? = nil) {
        self.content = content
        self.keyword = keyword
        self.style = style
        self.hideUserStatus = hideUserStatus
        self.hideGroupType = hideGroupType
        self.dateText = dateText
        self.conversationLeadingView = conversationLeadingView
        self.conversationTitleView = conversationTitleView
        self.conversationSubtitleView = conversationSubtitleView
        self.conversationTrailingView = conversationTrailingView
    }

    @Environment(\.cometChatTheme) private var theme
    @Environment(\.colorScheme) private var colorScheme

    public var body: some View {
        let resolved = ResolvedSearchRowStyle(style: style, theme: theme, colorScheme: colorScheme)
        // ONE branch per row, and the branch is the mapper's case — not a `switch` over a state,
        // which tears the subtree down and takes scroll position and focus with it.
        row(resolved)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(.rect)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("cometchat.search.row.\(content.id)")
    }

    @ViewBuilder
    private func row(_ resolved: ResolvedSearchRowStyle) -> some View {
        switch content {
        case let .conversation(conversation):
            SearchConversationRow(conversation: conversation, keyword: keyword, style: resolved,
                                  dateText: dateText,
                                  hideUserStatus: hideUserStatus, hideGroupType: hideGroupType,
                                  leadingView: conversationLeadingView,
                                  titleView: conversationTitleView,
                                  subtitleView: conversationSubtitleView,
                                  trailingView: conversationTrailingView)
        case let .message(entry):
            switch entry {
            case let .text(message, text), let .link(message, text):
                SearchMessageRow(message: message, text: text, keyword: keyword, style: resolved,
                                 isLink: entry.isLink)
            case let .image(message, text), let .video(message, text):
                SearchMediaRow(message: message, text: text, keyword: keyword, style: resolved,
                               isVideo: entry.isVideo)
            case let .audio(message, text), let .document(message, text):
                SearchAttachmentRow(message: message, text: text, keyword: keyword,
                                    style: resolved, isAudio: entry.isAudio)
            }
        }
    }
}

extension SearchMessageEntry {
    /// A link hit renders in the text row, with its target as plain untappable text (plan §7 D8).
    var isLink: Bool { if case .link = self { true } else { false } }
    var isVideo: Bool { if case .video = self { true } else { false } }
    var isAudio: Bool { if case .audio = self { true } else { false } }
}

// MARK: - Shared row furniture

extension ResolvedSearchRowStyle {
    /// The sender prefix as the row composes it: a **bare name** plus the Kit's separator, so the
    /// separator stays in one place and a fixture that carried `"Priya: "` could not hide a
    /// renderer that has none.
    func prefixed(_ subtitle: String, with senderPrefix: String?) -> String {
        guard let senderPrefix, !senderPrefix.isEmpty else { return subtitle }
        return CometChatStrings.senderPrefix(senderPrefix) + subtitle
    }

    /// A message row's subtitle: the prefix, then the mapper's marked body with its marks drawn
    /// (ENG-40701 / ENG-40702). Highlighting is laid over this by the row.
    func subtitle(_ text: SearchRowText, font: Font, color: Color) -> AttributedString {
        var prefix = AttributedString(prefixed("", with: text.senderPrefix))
        prefix.font = font
        prefix.foregroundColor = color
        return prefix + SearchRowRuns.styled(text.subtitle, font: font, color: color, style: self)
    }
}

/// Core's marks on a search row, drawn as the message bubble draws them — bold and italic as the
/// row font's traits, inline code monospaced, underline and strikethrough as lines, a mention in
/// v5's conversation-list mention colours (`primary`, the logged-in user's in `warning`, each
/// over its 20 % tint) — with one difference: a markdown link is the link colour and **nothing
/// more**. No `link` attribute and no underline, because the row's only destination is the
/// message (plan §7 D8).
enum SearchRowRuns {

    static func styled(_ text: AttributedString, font: Font, color: Color,
                       style: ResolvedSearchRowStyle) -> AttributedString {
        var out = text
        out.font = font
        out.foregroundColor = color
        for run in text.runs {
            let range = run.range
            if let formats = run[RichTextFormatsAttribute.self], !formats.isEmpty {
                var runFont = formats.contains(.inlineCode) ? font.monospaced() : font
                if formats.contains(.bold) { runFont = runFont.bold() }
                if formats.contains(.italic) { runFont = runFont.italic() }
                out[range].font = runFont
                if formats.contains(.underline) { out[range].underlineStyle = .single }
                if formats.contains(.strikethrough) { out[range].strikethroughStyle = .single }
                if formats.contains(.link) { out[range].foregroundColor = style.messageLinkTextColor }
            }
            if run[CometChatMentionAttribute.self] != nil {
                let tint = run[CometChatSelfMentionAttribute.self] == true
                    ? style.colors.warning : style.colors.primary
                out[range].foregroundColor = tint
                out[range].backgroundColor = tint.opacity(0.2)
            }
        }
        return out
    }
}

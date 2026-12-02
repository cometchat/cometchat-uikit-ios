import Foundation

// Search's strings (CometChatCore.md §9). Android's keys and translations where Android has the
// string; the Kit's own key where only v5 does.
//
// **Copy follows v5, keys are the Kit's own.** The empty state says "No results", not Android's
// "No Results" — appearance is v5's, and the casing is appearance.
//
// The seven chip titles are **localised here and keyed on the case**, which is the one place this
// component's strings differ in kind from Android's. Android's chip titles are string resources
// but its *selection logic* keys on the enum, while v5's keys on the English literal — so v5's
// rail could not be localised at all without breaking filtering (register S29). v6 keys on
// `SearchFilter` and looks the display string up off it, so translating these is safe.

extension CometChatStrings {

    // MARK: - Sections

    /// The Messages section's header — "Messages" (`cometchat_messages`).
    ///
    /// The Chats header reuses the Kit's existing `chats` key: the Kotlin View toolkit and v5 both
    /// say "Chats" and only Compose hardcodes "Conversations" (plan §7 D3).
    public static var searchMessages: String { s("cometchat_messages", "Messages") }

    /// The "Show More" footer under a capped section (`cometchat_show_more`).
    public static var searchShowMore: String { s("cometchat_show_more", "Show More") }

    // MARK: - The search field

    /// The unscoped placeholder. Reuses the Kit's existing `search` key.
    public static var searchPlaceholder: String { CometChatStrings.search }

    /// Scoped to a user — "Search for %@".
    public static func searchForUser(_ name: String) -> String {
        String(format: s("cometchat_search_for", "Search for %@"), name)
    }

    /// Scoped to a group — "Search in %@".
    public static func searchInGroup(_ name: String) -> String {
        String(format: s("cometchat_search_in", "Search in %@"), name)
    }

    // MARK: - States

    /// The initial state's title — "Start Your Search".
    public static var searchInitialTitle: String {
        s("cometchat_search_initial_title", "Start Your Search")
    }

    /// The initial state's subtitle.
    public static var searchInitialSubtitle: String {
        s("cometchat_search_initial_subtitle",
          "Search for messages, conversations, photos, links and more")
    }

    /// The empty state's title — v5's casing, not Android's "No Results".
    public static var searchEmptyTitle: String { s("cometchat_search_empty_title", "No results") }

    /// The empty state's subtitle, which carries the query. v5 embeds a newline and curly quotes;
    /// both are appearance and both are kept.
    public static func searchEmptySubtitle(_ query: String) -> String {
        String(format: s("cometchat_search_empty_subtitle",
                         "There were no results for “%@”\nTry a new search"), query)
    }

    /// The error state's title — "Oops!".
    public static var searchErrorTitle: String { s("cometchat_search_error_title", "Oops!") }

    /// The error state's subtitle.
    public static var searchErrorSubtitle: String {
        s("cometchat_search_error_subtitle",
          "Looks like something went wrong. Please try again.")
    }

    // MARK: - Media labels

    /// "1 Image" / "%@ Images", and the three siblings. The singular and plural are separate keys
    /// rather than one format, because that is how v5 and Android both hold them.
    public static func searchImageCount(_ count: Int) -> String {
        count == 1 ? s("cometchat_image_count_one", "1 Image")
                   : String(format: s("cometchat_image_count_many", "%@ Images"), "\(count)")
    }

    public static func searchVideoCount(_ count: Int) -> String {
        count == 1 ? s("cometchat_video_count_one", "1 Video")
                   : String(format: s("cometchat_video_count_many", "%@ Videos"), "\(count)")
    }

    public static func searchAudioCount(_ count: Int) -> String {
        count == 1 ? s("cometchat_audio_count_one", "1 Audio")
                   : String(format: s("cometchat_audio_count_many", "%@ Audios"), "\(count)")
    }

    public static func searchFileCount(_ count: Int) -> String {
        count == 1 ? s("cometchat_file_count_one", "1 File")
                   : String(format: s("cometchat_file_count_many", "%@ Files"), "\(count)")
    }

    /// The `· N Files` / `· N Audio` suffix, which appears only when there is **both** a caption
    /// and more than one attachment.
    public static func searchAttachmentSuffix(_ label: String) -> String {
        String(format: s("cometchat_search_attachment_suffix", "· %@"), label)
    }

    // MARK: - Fallbacks

    /// A card message with no text — "Card".
    public static var searchCardFallback: String { s("cometchat_card", "Card") }

    /// Everything else with nothing to say — "Message". This is what an unrestricted type search
    /// surfaces, which is register S1 and is copied.
    public static var searchMessageFallback: String { s("cometchat_message", "Message") }

    // MARK: - The chips

    /// A chip's display title. Keyed on the case, never compared as a literal — that is what makes
    /// the rail localisable at all (register S29).
    public static func searchFilterTitle(_ filter: SearchFilter) -> String {
        switch filter {
        case .unread: s("cometchat_unread", "Unread")
        case .groups: s("cometchat_groups", "Groups")
        case .photos: s("cometchat_photos", "Photos")
        case .videos: s("cometchat_videos", "Videos")
        case .links: s("cometchat_links", "Links")
        case .documents: s("cometchat_documents", "Documents")
        case .audio: s("cometchat_audio", "Audio")
        }
    }

    /// A chip's SF Symbol.
    ///
    /// **One icon table, not v5's two.** v5 ships `originalFilterItems` and
    /// `SearchUtils.filterItem(for:)`, which disagree on the Unread, Groups and Audio glyphs
    /// depending on whether the host called `set(searchFilters:)` — register S24. The glyphs here
    /// are the default table's, which is the one the recorded snapshots show and therefore the one
    /// appearance is pinned to.
    public static func searchFilterIcon(_ filter: SearchFilter) -> String {
        switch filter {
        case .unread: "message.badge"
        case .groups: "person.2"
        case .photos: "photo"
        case .videos: "video"
        case .links: "link"
        case .documents: "doc.text"
        case .audio: "headphones"
        }
    }
}

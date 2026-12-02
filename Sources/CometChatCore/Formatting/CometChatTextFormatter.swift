import Foundation
import Observation
import CometChatSDK

/// Which surface text is formatted for. Android: `UIKitConstants.FormattingType`
/// (`chatuikit-core/…/constants/UIKitConstants.kt:91-93`).
public enum FormattingType: Hashable, Sendable {
    case messageBubble
    case messageComposer
    case conversations
}

/// Which side a bubble sits on, for formatting. Android:
/// `UIKitConstants.MessageBubbleAlignment` (`UIKitConstants.kt:120-122`).
///
/// Named apart from the toolkits' own alignment types so neither collides with it.
public enum FormattingBubbleAlignment: Hashable, Sendable {
    case right
    case left
    case center
}

/// The state Android's abstract `CometChatTextFormatter` holds for every formatter
/// (Compose `CometChatTextFormatter.kt:15-22`; View `:29-36`).
///
/// A Swift protocol cannot store it, so each formatter owns one of these and the protocol
/// reads it. `@Observable` is the Swift form of Compose's `MutableState` and the View
/// toolkit's `LiveData`: SwiftUI observes it directly, UIKit through observation tracking.
@MainActor
@Observable
public final class CometChatTextFormatterState {
    /// Android: the constructor's `trackingCharacter`. Fixed for the formatter's life.
    public let trackingCharacter: Character
    public var suggestionItemList: [SuggestionItem] = []
    public var tagInfoMessage: String = ""
    public var tagInfoVisibility: Bool = false
    public var selectedList: [SuggestionItem] = []
    public var showLoadingIndicator: Bool = false
    /// Android's private `disableSuggestions`, written by the protected
    /// `setDisableSuggestions`. What the composer reads is the formatter's
    /// `disableSuggestions`, which a formatter may compute instead — the mentions
    /// formatter does, so this stored flag is never read for it (CMF:414-421).
    public var disableSuggestions: Bool = false
    public var user: User?
    public var group: Group?

    public init(trackingCharacter: Character) {
        self.trackingCharacter = trackingCharacter
    }
}

/// Formats message text for a surface and supplies suggestions while typing.
///
/// Android has it twice, one abstract class per toolkit (Compose
/// `presentation/shared/formatters/CometChatTextFormatter.kt`, View
/// `shared/formatters/CometChatTextFormatter.kt`); the two are the same apart from the text
/// type and one live-composer hook. iOS has it once. Formatters work on Foundation
/// `AttributedString` and mark their runs with Core's attribute keys; each toolkit renders
/// those marks.
///
/// Every requirement below has Android's default, so a formatter implements only
/// `formatterState`, `search(_:)` and `onScrollToBottom()` — Android's two abstract members.
@MainActor
public protocol CometChatTextFormatter: AnyObject {

    /// The state Android's base class stores. Hold one `CometChatTextFormatterState`.
    var formatterState: CometChatTextFormatterState { get }

    /// Search for suggestions for the text typed after the tracking character; `nil` when
    /// no query is active. Android: `search(context, queryString)`.
    func search(_ queryString: String?)

    /// The suggestion list was scrolled to its end. Android: `onScrollToBottom()`.
    func onScrollToBottom()

    /// A suggestion was picked. Android default: nothing.
    func onItemClick(_ suggestionItem: SuggestionItem, user: User?, group: Group?)

    /// Called with the message about to be sent. Android default: nothing.
    func handlePreMessageSend(_ baseMessage: BaseMessage)

    func prepareLeftMessageBubbleSpan(_ baseMessage: BaseMessage, _ text: AttributedString) -> AttributedString
    func prepareRightMessageBubbleSpan(_ baseMessage: BaseMessage, _ text: AttributedString) -> AttributedString
    func prepareComposerSpan(_ baseMessage: BaseMessage, _ text: AttributedString) -> AttributedString
    func prepareConversationSpan(_ baseMessage: BaseMessage, _ text: AttributedString) -> AttributedString

    /// The reply and edit preview panels. Android default: `prepareComposerSpan`.
    func preparePreviewSpan(_ baseMessage: BaseMessage, _ text: AttributedString) -> AttributedString

    /// Strip this formatter's display markup back to its wire tokens. Android default:
    /// the text unchanged — mentions keep their token in the text.
    func getOriginalText(_ text: String) -> String

    /// Style this formatter's tokens in the live composer, attributes only, never the
    /// characters. Default: nothing.
    ///
    /// The one place the Android toolkits differ in shape: the View toolkit's
    /// `applyComposerSpans(editable)` styles the editable in place (View `:182`); Compose's
    /// `composerVisualTransformation()` returns a display-only transformation (Compose
    /// `:124`). Both only style the tokens and leave the text on the wire unchanged, which
    /// is what this does to the composer's `AttributedString`; each toolkit renders it.
    func applyComposerSpans(_ text: inout AttributedString)

    /// The selected suggestions changed. Android default: nothing.
    func observeSelectionList(_ selectedSuggestionItemList: [SuggestionItem])

    /// Android `setGroup(group)`; open, so a formatter may do more than store it.
    func setGroup(_ group: Group?)
    /// Android `setUser(user)`.
    func setUser(_ user: User?)

    /// Android `getDisableSuggestions()`; open.
    var disableSuggestions: Bool { get }
}

// MARK: - Android's defaults

public extension CometChatTextFormatter {

    func onItemClick(_ suggestionItem: SuggestionItem, user: User?, group: Group?) {}

    func handlePreMessageSend(_ baseMessage: BaseMessage) {}

    func prepareLeftMessageBubbleSpan(_ baseMessage: BaseMessage, _ text: AttributedString) -> AttributedString { text }
    func prepareRightMessageBubbleSpan(_ baseMessage: BaseMessage, _ text: AttributedString) -> AttributedString { text }
    func prepareComposerSpan(_ baseMessage: BaseMessage, _ text: AttributedString) -> AttributedString { text }
    func prepareConversationSpan(_ baseMessage: BaseMessage, _ text: AttributedString) -> AttributedString { text }

    func preparePreviewSpan(_ baseMessage: BaseMessage, _ text: AttributedString) -> AttributedString {
        prepareComposerSpan(baseMessage, text)
    }

    func getOriginalText(_ text: String) -> String { text }

    func applyComposerSpans(_ text: inout AttributedString) {}

    func observeSelectionList(_ selectedSuggestionItemList: [SuggestionItem]) {}

    func setGroup(_ group: Group?) { formatterState.group = group }
    func setUser(_ user: User?) { formatterState.user = user }

    var disableSuggestions: Bool { formatterState.disableSuggestions }
}

// MARK: - Android's final members

public extension CometChatTextFormatter {

    /// Dispatch to the surface's `prepare…Span`. Android: `prepareMessageString`
    /// (Compose `:64-83`, View `:85-107`). A bubble that is not RIGHT — CENTER included —
    /// takes the left span; any type other than bubble or conversations takes the composer
    /// span.
    func prepareMessageString(_ baseMessage: BaseMessage,
                              _ text: AttributedString,
                              messageBubbleAlignment: FormattingBubbleAlignment,
                              formattingType: FormattingType) -> AttributedString {
        switch formattingType {
        case .messageBubble:
            messageBubbleAlignment == .right
                ? prepareRightMessageBubbleSpan(baseMessage, text)
                : prepareLeftMessageBubbleSpan(baseMessage, text)
        case .conversations:
            prepareConversationSpan(baseMessage, text)
        case .messageComposer:
            prepareComposerSpan(baseMessage, text)
        }
    }

    /// Android `getTrackingCharacter()`.
    var trackingCharacter: Character { formatterState.trackingCharacter }
    /// Android `getId()` — the tracking character.
    var id: Character { formatterState.trackingCharacter }

    /// Android `getSuggestionItemList()`.
    var suggestionItemList: [SuggestionItem] { formatterState.suggestionItemList }
    func setSuggestionItemList(_ suggestionItemList: [SuggestionItem]) {
        formatterState.suggestionItemList = suggestionItemList
    }

    /// Android `getShowLoadingIndicator()`.
    var showLoadingIndicator: Bool { formatterState.showLoadingIndicator }
    func setShowLoadingIndicator(_ show: Bool) { formatterState.showLoadingIndicator = show }

    /// Android `getTagInfoMessage()`.
    var tagInfoMessage: String { formatterState.tagInfoMessage }
    func setInfoText(_ tagInfoMessage: String) { formatterState.tagInfoMessage = tagInfoMessage }

    /// Android `getTagInfoVisibility()`.
    var tagInfoVisibility: Bool { formatterState.tagInfoVisibility }
    func setInfoVisibility(_ tagInfoVisible: Bool) { formatterState.tagInfoVisibility = tagInfoVisible }

    /// Android `getSelectedList()`.
    var selectedList: [SuggestionItem] { formatterState.selectedList }
    /// Store the selection, then tell the formatter. Android `setSelectedList` (Compose
    /// `:128-131`, View `:189-193`).
    func setSelectedList(_ selectedSuggestionItemList: [SuggestionItem]) {
        formatterState.selectedList = selectedSuggestionItemList
        observeSelectionList(selectedSuggestionItemList)
    }

    /// Android's protected `setDisableSuggestions`.
    func setDisableSuggestions(_ disableSuggestions: Bool) {
        formatterState.disableSuggestions = disableSuggestions
    }

    /// Android `getUser()` / `getGroup()`.
    var user: User? { formatterState.user }
    var group: Group? { formatterState.group }
}

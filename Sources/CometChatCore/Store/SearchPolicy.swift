import Foundation

/// The behaviour-override seam, as `ConversationsPolicy` and `MessageListPolicy` are.
///
/// **It carries values, not closures, and that is a finding rather than a choice.** Android's
/// `CometChatSearchViewModel` declares no `open fun` at all: its public surface is seven flows and
/// eleven functions, every one of them a setter, a getter or a command. There is no overridable
/// decision to mirror — unlike Conversations, whose `willUpdateIncrementUnreadCount` is what gave
/// that component's policy its shape.
///
/// Every member is defaulted, so `.init()` is the shipping behaviour and overriding one costs one
/// line. The three numbers are values rather than constants precisely so the Storybook and the
/// store's tests can drive the state machine without spending 450 ms of wall clock per keystroke —
/// a wall-clock wait is a CI flake waiting to happen.
public struct SearchPolicy: Sendable, Equatable {

    /// Typing debounce. **Android's 450 ms, over v5's 200**, because it is behaviour and Android
    /// is the behaviour authority.
    public var debounceDelay: Duration

    /// The page size with a chip selected, or with no text.
    public var pageSize: Int

    /// The page size when text is present and no chip is selected — the preview shape. This flip
    /// IS the cap mechanism: a section holds three rows because three is what was fetched, "See
    /// More" pages by three, and any chip selection restores the full page and suppresses the
    /// footer. v5's display-count caps are not ported.
    public var previewPageSize: Int

    /// Whether deselecting the last chip restores the configured set.
    ///
    /// `true` is plan §7 D5 — Android's permanent chip loss overruled. The switch exists so a team
    /// porting an Android app can match it exactly if it has to; it is the Users component's
    /// policy-switch form, inverted, so the behaviour we want is the default and Android's defect
    /// is reachable rather than the other way round.
    public var restoresChipsOnLastDeselect: Bool

    /// How long a chip tap is ignored after the last one — Android's 50 ms lock. Compose has none;
    /// the View toolkit is the authority, so both iOS toolkits take it.
    public var chipTapInterval: Duration

    public init(debounceDelay: Duration = .milliseconds(450),
                pageSize: Int = 15,
                previewPageSize: Int = 3,
                restoresChipsOnLastDeselect: Bool = true,
                chipTapInterval: Duration = .milliseconds(50)) {
        self.debounceDelay = debounceDelay
        self.pageSize = pageSize
        self.previewPageSize = previewPageSize
        self.restoresChipsOnLastDeselect = restoresChipsOnLastDeselect
        self.chipTapInterval = chipTapInterval
    }

    /// The shipping behaviour.
    public static let `default` = SearchPolicy()

    /// Everything immediate, for tests and the Storybook: no debounce, no tap lock.
    public static let immediate = SearchPolicy(debounceDelay: .zero, chipTapInterval: .zero)
}

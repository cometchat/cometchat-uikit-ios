import SwiftUI
import AppSupport
import CometChatSwiftUI
import CometChatSDK

/// An agent's chat — Android's `AIAssistantChatScreen.kt`: the header (back, New Chat, History)
/// over the message list and the composer, with attachments, voice and stickers hidden. History
/// opens as the apps' bottom sheet; a row opens that conversation and New Chat a fresh one, both in
/// this chat's place.
struct AIChatScreen: View {
    let agent: CometChatSDK.User

    @Environment(\.dismiss) private var dismiss
    @State private var conversation = AgentConversation()
    @State private var showsHistory = false

    var body: some View {
        chat
            // The header is the bar. The navigation bar stays, empty and clear (``chatNavigationBar()``).
            .chatNavigationBar(band: .list)
            // No back button takes the system's edge-swipe back with it (AppSupport puts it back).
            .edgeSwipeBack()
            // In a stack, which carries the history's title and close button.
            .bottomSheet(isPresented: $showsHistory) {
                NavigationStack {
                    CometChatSwiftUI.CometChatAIAssistantChatHistory(
                        user: agent,
                        onClose: { showsHistory = false },
                        onNewChatClick: {
                            showsHistory = false
                            conversation.open(nil)
                        },
                        onMessageClicked: { picked in
                            showsHistory = false
                            conversation.open(picked)
                        })
                }
            }
    }

    /// The list fills the screen; the header is a bar on its top edge and the composer one on its
    /// bottom edge, so the list scrolls under both. On iOS 26 the bars are `safeAreaBar`s, which
    /// also extend the list's scroll edge effects under them: the rows fade softly behind the
    /// header and the composer, over the bars' full height. Hosted as plain `safeAreaInset`s the
    /// effect stopped at the bars' edge. Before iOS 26 there is no edge effect and the
    /// bars are `safeAreaInset`s — the master apps' `ChatLayout`.
    @ViewBuilder private var chat: some View {
        let list = CometChatSwiftUI.CometChatMessageList(
            user: agent,
            // The conversation the history picked; none is a fresh one, which shows the greeting.
            parentMessage: conversation.root,
            startFromUnreadMessages: true)
            // A new conversation is a new list.
            .id(conversation.session)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        if #available(iOS 26.0, *) {
            list
                .safeAreaBar(edge: .top, spacing: 0) { header }
                .safeAreaBar(edge: .bottom, spacing: 0) { composer }
        } else {
            list
                .safeAreaInset(edge: .top, spacing: 0) { header }
                .safeAreaInset(edge: .bottom, spacing: 0) { composer }
        }
    }

    /// The header shows New Chat and History for an agent, and no call buttons.
    private var header: some View {
        CometChatSwiftUI.CometChatMessageHeader(
            user: agent,
            onBack: { dismiss() },
            onAiNewChatClicked: { conversation.open(nil) },
            onAiChatHistoryClicked: { showsHistory = true })
    }

    private var composer: some View {
        CometChatSwiftUI.CometChatMessageComposer(
            user: agent,
            // A conversation's replies go to its thread.
            parentMessageId: conversation.root?.id ?? -1,
            hideAttachmentButton: true,
            hideVoiceRecordingButton: true,
            hideStickersButton: true)
            .id(conversation.session)
    }
}

/// **An agent chat's conversation.** An AI assistant's chat is a set of conversations, each the
/// thread under its first message; the history sheet picks one, New Chat starts another. The list
/// and the composer start over when ``session`` changes.
@Observable
final class AgentConversation {
    /// The conversation's root message; `nil` for a new conversation.
    private(set) var root: BaseMessage?
    /// A new value for every conversation opened, including a second New Chat.
    private(set) var session = UUID()

    func open(_ root: BaseMessage?) {
        self.root = root
        session = UUID()
    }
}

extension View {
    /// **The navigation bar of a screen whose bar is the Kit's header** (the agent's chat): kept,
    /// but empty and clear. A hidden bar comes back when the pop starts and is drawn across both
    /// screens, so the list's large title and search field showed over the chat during the swipe
    /// back (ENG-58003); a bar that stays cross-fades to the list's with the transition.
    ///
    /// Before iOS 26 a bar takes every touch across its whole frame, items or not, so lying over
    /// the header it swallowed the back button's and the ⋯ menu's taps (ENG-60318). There the
    /// header starts below the bar, and the bar is the band above it, opaque, with no line under
    /// it, in the colour behind the header (ENG-58553 did the same in the UIKit apps): the list's
    /// on a chat (the header floats over it), the header's own fill on a thread.
    func chatNavigationBar(band: ChatNavigationBarBand = .header) -> some View { modifier(ChatNavigationBar(band: band)) }
}

/// What the band above the header is painted with before iOS 26.
enum ChatNavigationBarBand {
    /// The header's own fill (`background1`): a screen that paints it behind the header.
    case header
    /// The message list's background (`background3`, `background2` in dark): a chat's header floats over it.
    case list
}

private struct ChatNavigationBar: ViewModifier {
    let band: ChatNavigationBarBand
    @Environment(\.cometChatTheme) private var theme
    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        let bar = content
            .navigationTitle("")
            .navigationBarTitleDisplayMode(.inline)
            .navigationBarBackButtonHidden(true)
            // Asked for by name: SwiftUI drops a bar that has nothing in it.
            .toolbar(.visible, for: .navigationBar)
        if #available(iOS 26.0, *) {
            bar
                .toolbarBackground(.hidden, for: .navigationBar)
                .background(ChatNavigationBarInset().accessibilityHidden(true))
        } else {
            let c = theme.colors(for: colorScheme)
            let color: Color = switch band {
            case .header: c.background1
            case .list: colorScheme == .dark ? c.background2 : c.background3
            }
            bar.background(ChatNavigationBarBandPainter(color: color).accessibilityHidden(true))
        }
    }
}

/// Before iOS 26: paints the bar opaque in `color` with no line under it, as the UIKit apps do
/// (`clearNavigationBar()`). The appearance goes on the screen's navigation item, which is what
/// the stack's bar reads; SwiftUI's `toolbarBackground` keeps the bar's bottom line.
private struct ChatNavigationBarBandPainter: UIViewControllerRepresentable {
    let color: Color
    func makeUIViewController(context: Context) -> ChatNavigationBarBandController { ChatNavigationBarBandController() }
    func updateUIViewController(_ controller: ChatNavigationBarBandController, context: Context) {
        controller.color = UIColor(color)
    }
}

/// Nothing to draw; it finds the screen the stack shows and gives its navigation item the band.
final class ChatNavigationBarBandController: UIViewController {
    var color: UIColor = .clear { didSet { apply() } }

    override func loadView() {
        let view = UIView(frame: .zero)
        view.isUserInteractionEnabled = false
        view.isHidden = true
        self.view = view
    }

    override func didMove(toParent parent: UIViewController?) {
        super.didMove(toParent: parent)
        apply()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        apply()
    }

    private func apply() {
        guard let navigation = navigationController else { return }
        var screen: UIViewController = self
        while let parent = screen.parent, parent !== navigation { screen = parent }
        let appearance = UINavigationBarAppearance()
        appearance.configureWithOpaqueBackground()
        appearance.backgroundColor = color
        appearance.shadowColor = .clear
        let item = screen.navigationItem
        item.standardAppearance = appearance
        item.scrollEdgeAppearance = appearance
        item.compactAppearance = appearance
        item.compactScrollEdgeAppearance = appearance
    }
}

/// iOS 26 and later: takes the clear bar's height back off the screen's safe area, so the header keeps its place
/// under the status bar and the bar lies over it. The bar has no items: every touch reaches the
/// header. The UIKit twin is `AIChatViewController.viewWillLayoutSubviews`.
@available(iOS 26.0, *)
private struct ChatNavigationBarInset: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> ChatNavigationBarInsetController { ChatNavigationBarInsetController() }
    func updateUIViewController(_ controller: ChatNavigationBarInsetController, context: Context) {}
}

/// Nothing to draw; it is laid out with the screen, which is when the bar's height is read.
@available(iOS 26.0, *)
final class ChatNavigationBarInsetController: UIViewController {

    override func loadView() {
        let view = UIView(frame: .zero)
        view.isUserInteractionEnabled = false
        view.isHidden = true
        self.view = view
    }

    // SwiftUI adds this controller once the screen is on its stack: the inset is in place before
    // the screen's first layout, so the header never starts under the bar.
    override func didMove(toParent parent: UIViewController?) {
        super.didMove(toParent: parent)
        apply()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        apply()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        apply()
    }

    private func apply() {
        guard let navigation = navigationController else { return }
        // The screen: the controller the stack shows, whose safe area the bar adds to.
        var screen: UIViewController = self
        while let parent = screen.parent, parent !== navigation { screen = parent }
        let barHeight = navigation.isNavigationBarHidden ? 0 : navigation.navigationBar.frame.height
        if screen.additionalSafeAreaInsets.top != -barHeight { screen.additionalSafeAreaInsets.top = -barHeight }
    }
}

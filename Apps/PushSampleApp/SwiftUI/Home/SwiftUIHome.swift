import SwiftUI
import AppSupport
import AppSupportPush
import CometChatSwiftUI
import CometChatSDK

/// The SwiftUI push sample app's home, straight after sign-in: Android's push sample
/// (`sample-app-compose-push/appflow/AppFlowScreen.kt`) — Chats, Calls, Users, Groups and
/// Notifications. The tab
/// bar is the system's, so on iOS 26 it is Liquid Glass with the lists travelling beneath it. A
/// tapped notification lands here (`PushRouter`): the chat, or the thread, opens on the Chats tab.
struct SwiftUIHome: View {
    let flow: AppFlow
    /// The account menu's screens, pushed onto the Chats tab's stack (v5's
    /// `HomeScreenViewController.swift:318-339`; Android's Chats menu).
    @State private var menuRoute: ChatsMenuRoute?
    /// The chat the Chats tab shows: a row's, or one the Kit asked for (`openChat` below).
    @State private var openChat: ChatTarget?

    @State private var selected: HomeTab = .chats
    /// iPad: what the detail column beside the tabs shows (SwiftUISplitRouting.swift).
    @State private var splitRoute: SplitRoute?
    @Environment(\.horizontalSizeClass) private var sizeClass

    /// v5 picks the split on an iPad (`SceneDelegate.swift:42-46`), on the device, not the width:
    /// a narrow window collapses the same split.
    private var isPad: Bool { UIDevice.current.userInterfaceIdiom == .pad }

    var body: some View {
        if isPad {
            AppSplitView(selection: $splitRoute) {
                tabs.splitDetail { (route: SplitRoute) in splitRoute = route }
            } detail: { route in
                SplitRouteScreen(route: route, onClose: { splitRoute = nil })
            }
            // `--split-compact`: collapsed, as in Slide Over — which a UI test cannot open.
            .environment(\.horizontalSizeClass, LaunchOptions.current.splitCompact ? .compact : sizeClass)
        } else {
            tabs
        }
    }

    private var tabs: some View {
        TabView(selection: $selected) {
            Tab(value: HomeTab.chats) {
                SwiftUIChatsTab(accountMenu: AnyView(AccountMenu(flow: flow) { menuRoute = $0 }),
                                menuRoute: $menuRoute,
                                openChat: $openChat)
            } label: { label(.chats) }
            Tab(value: HomeTab.calls) {
                HomeSwiftUICalls()
            } label: { label(.calls) }
            Tab(value: HomeTab.users) {
                HomeSwiftUIUsers()
            } label: { label(.users) }
            Tab(value: HomeTab.groups) {
                HomeSwiftUIGroups()
            } label: { label(.groups) }
            Tab(value: HomeTab.notifications) {
                HomeSwiftUINotifications()
            } label: { label(.notifications) }
        }
        .tint(AppTheme.primary)
        // The Kit's `openChat` UI event — a mention tapped in a message, as the React UI Kit
        // opens that user's chat. The chat opens on the Chats tab, over whatever that tab showed.
        .onCometChatOpenChat { user, group in
            guard user != nil || group != nil else { return }
            let target = ChatTarget(user: user, group: group, messageID: nil)
            if isPad {
                splitRoute = .chat(target)
                return
            }
            menuRoute = nil
            selected = .chats
            openChat = target
        }
        // A tapped notification. One that launched the app waits in the router until this home is
        // on screen, and arrives the moment it attaches.
        .onAppear { PushRouter.shared.attach { handle($0) } }
        .onDisappear { PushRouter.shared.detach() }
    }

    /// Opens what a notification is about. A chat opens on the Chats tab, over whatever that tab
    /// showed; a reply in a thread opens its thread (`SwiftUIChatsTab`).
    private func handle(_ route: PushRoute) {
        switch route {
        case .chat(let chat):
            Task { @MainActor in
                guard let target = await ChatTarget.resolve(push: chat) else { return }
                // iPad: beside the tabs, a thread reply as its thread (`SplitRouteScreen`).
                if isPad {
                    splitRoute = .chat(target)
                    return
                }
                menuRoute = nil
                selected = .chats
                openChat = target
            }
        case .notificationsFeed:
            // A campaign notification: the feed it is part of.
            menuRoute = nil
            selected = .notifications
        }
    }

    /// The UIKit app's icons (`UIKitHomeController.viewDidLoad`): the outline symbol, and its
    /// `.fill` only for the selected tab. SwiftUI's tab bar fills every symbol by default, so the
    /// variant is switched off and the selected one named explicitly.
    private func label(_ tab: HomeTab) -> some View {
        Label(tab.title, systemImage: selected == tab ? tab.symbol + ".fill" : tab.symbol)
            .environment(\.symbolVariants, .none)
    }
}

enum HomeTab: Hashable {
    case chats, calls, users, groups, notifications

    var title: String {
        switch self {
        case .chats: AppStrings.chats
        case .calls: AppStrings.calls
        case .users: AppStrings.users
        case .groups: AppStrings.groups
        case .notifications: AppStrings.notifications
        }
    }

    var symbol: String {
        switch self {
        case .chats: "bubble.left.and.bubble.right"
        case .calls: "phone"
        case .users: "person"
        case .groups: "person.2"
        case .notifications: "bell"
        }
    }
}

/// The Calls tab, as v5's sample app has it: the call log, and a row opens its details. The
/// call-back button rings by itself; the app's root presenter (PushSampleApp.swift) shows the call.
struct HomeSwiftUICalls: View {
    @State private var opened: OpenedCallLog?

    var body: some View {
        NavigationStack {
            CometChatCallLogs(
                embedsNavigationStack: false,
                onItemClick: { opened = OpenedCallLog(log: $0) },
                onError: { print("call logs error:", $0.message) })
            .splitDestination(item: $opened, route: SplitRoute.callLog) { opened in
                CometChatCallLogDetails(callLog: opened.log,
                                        onError: { print("call log details error:", $0.message) })
            }
        }
    }
}

/// A call log the details screen is open for. `ChatCallLog` is not `Hashable`; its session is
/// its identity.
struct OpenedCallLog: Identifiable, Hashable {
    let log: ChatCallLog
    var id: String { log.id }
    static func == (lhs: OpenedCallLog, rhs: OpenedCallLog) -> Bool { lhs.id == rhs.id }
    func hash(into hasher: inout Hasher) { hasher.combine(id) }
}

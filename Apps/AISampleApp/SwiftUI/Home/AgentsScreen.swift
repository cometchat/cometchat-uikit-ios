import SwiftUI
import AppSupport
import CometChatSwiftUI
import CometChatSDK

/// The AI sample's home, straight after sign-in: Android's `AIAssistantUsersScreen.kt` — the users
/// list filtered to the agentic role, titled "AI Agents", with the signed-in user's avatar in the
/// bar. A tap opens that agent's chat.
struct AgentsScreen: View {
    let flow: AppFlow
    /// v5's builder: `set(limit: 30).set(roles: ["@agentic"])`. Held, so the list keeps one request
    /// across renders; the search field hands the same builder on.
    @State private var agents = UsersRequest.UsersRequestBuilder().set(limit: 30).set(roles: ["@agentic"])
    @State private var chat: AIChatTarget?

    var body: some View {
        NavigationStack {
            CometChatSwiftUI.CometChatUsers(
                userRequestBuilder: agents,
                searchRequestBuilder: agents,
                // This screen owns the stack: a stack inside a stack drops pushes.
                embedsNavigationStack: false,
                title: AppStrings.aiAgents,
                onItemClick: { chat = AIChatTarget(agent: $0) },
                onError: { print("ai agents error:", $0.message) })
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) { AccountMenu(flow: flow) }
            }
            .navigationDestination(item: $chat) { AIChatScreen(agent: $0.agent) }
        }
    }
}

/// An agent whose chat is open.
struct AIChatTarget: Hashable, Identifiable {
    let agent: CometChatSDK.User
    var id: String { agent.uid ?? "" }
    static func == (lhs: AIChatTarget, rhs: AIChatTarget) -> Bool { lhs.id == rhs.id }
    func hash(into hasher: inout Hasher) { hasher.combine(id) }
}

/// The signed-in user's avatar and its menu, as Android's AI sample has them: the name (no action),
/// Logout, and the version line. The avatar is v5's: 30 pt, initials on the primary colour until the
/// image loads.
struct AccountMenu: View {
    let flow: AppFlow
    /// The Language & Direction sheet: the menu's own, as the menu closes when an entry is picked.
    @State private var showsPreferences = false

    var body: some View {
        Menu {
            Button(flow.signedInName, systemImage: "person.circle") {}
            // The app language and the Kit direction, after sign-in too.
            AppPreferencesMenuItem(isPresented: $showsPreferences)
            Button(AppStrings.logout, systemImage: "rectangle.portrait.and.arrow.right", role: .destructive) {
                Task { await flow.signOut() }
            }
            Button(AccountInfo.versionLabel) {}.disabled(true)
        } label: {
            CometChatAvatar(title: flow.signedInName, url: flow.signedInAvatar, size: 30,
                            backgroundColor: AppTheme.primary, textColor: .white,
                            font: .caption.weight(.medium))
                // The pure layer's avatar draws initials until it is given a loader; the connected
                // components bring the Kit's shared one, and this one is the app's own.
                .cometChatImageSource(CometChatSharedImageSource())
        }
        .sheet(isPresented: $showsPreferences) { AppPreferencesScreen(preferences: flow.preferences) }
        .accessibilityLabel(flow.signedInName)
    }
}

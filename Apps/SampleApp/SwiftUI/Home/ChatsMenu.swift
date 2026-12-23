import SwiftUI
import AppSupport
import CometChatSwiftUI

/// The screens the Chats bar's account menu pushes onto the Chats tab's stack.
enum ChatsMenuRoute: Hashable, Identifiable {
    case newChat, savedMessages
    var id: Self { self }
}

/// The Chats bar's account menu, as Android's sample app has it (`HomeScreen.kt`): titled with the
/// app's version — Create conversation, Saved Messages, the signed-in user's name (no action),
/// Logout. v5's menu minus AI Assistants, which the sample leaves to the master app. The button is
/// the signed-in user's avatar, as v5's is.
struct AccountMenu: View {
    let flow: AppFlow
    let open: (ChatsMenuRoute) -> Void
    /// The Language & Direction sheet: the menu's own, as the menu closes when an entry is picked.
    @State private var showsPreferences = false

    var body: some View {
        Menu {
            Section(AppFlow.appVersion) {
                Button(AppStrings.createConversation, systemImage: "plus.bubble") { open(.newChat) }
                Button(AppStrings.savedMessages, systemImage: "bookmark") { open(.savedMessages) }
                // The app language and the Kit direction, after sign-in too.
                AppPreferencesMenuItem(isPresented: $showsPreferences)
                // v5's entry has an empty handler: the name is shown, not acted on.
                Button(flow.signedInName, systemImage: "person.circle") {}
                Button(AppStrings.logout, systemImage: "rectangle.portrait.and.arrow.right", role: .destructive) {
                    Task { await flow.signOut() }
                }
            }
        } label: {
            // v5: the avatar at 30 pt, initials in Caption1 medium on the primary colour until the
            // image loads.
            CometChatAvatar(title: flow.signedInName, url: flow.signedInAvatar, size: 30,
                            backgroundColor: AppTheme.primary, textColor: .white,
                            font: .caption.weight(.medium))
                // The pure avatar loads nothing by itself: a host drawing one gives it the
                // Kit's image source, as the connected components do.
                .cometChatImageSource(CometChatSharedImageSource())
        }
        .sheet(isPresented: $showsPreferences) { AppPreferencesScreen(preferences: flow.preferences) }
        .accessibilityLabel(flow.signedInName)
    }
}

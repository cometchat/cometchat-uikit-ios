import SwiftUI
import CometChatSwiftUI
import CometChatUI
import CometChatCore
import CometChatSDK

// The SwiftUI toolkit's User Details — a Sample screen, as Group Details is (GroupFlows.swift).
// Behaviour is the Kotlin master app's `UserDetailsActivity` (`uikit-android@fd4ae7b16`); the look
// is v5's `UserDetailsViewController` (`uikit-ios@0ae93423b`, master-app `DetailsPage/`). Opened
// from the chat header's "View details" on a one-to-one chat. The UIKit twin is
// UserDetailsViewController.swift; both draw UserDetailsViewModel.swift, and what both say and call
// is UserDetailsSDK.swift.
// The plan, with every Android/v5 difference and its choice: plans/ios-uikit-v6-sample-user-details/plan.md.

struct UserDetailsScreen: View {
    @State private var model: UserDetailsViewModel
    @State private var confirming: UserDetailsText.Confirmation?
    @State private var toast: CometChatToastMessage?
    @State private var showsPinned = false
    /// A tapped pinned message: back to the chat underneath, at the message (v5
    /// `UserDetailsViewController.swift:305-321`).
    private let onPinnedMessage: ((CometChatSDK.BaseMessage) -> Void)?

    @Environment(\.cometChatTheme) private var theme
    @Environment(\.colorScheme) private var colorScheme

    /// - Parameters:
    ///   - conversation: the chat with the user, when the caller already has it. Fetched on opening
    ///     otherwise.
    ///   - seeded: a fixture screen for the UI tests — no fetch, no listener, no SDK.
    init(user: CometChatSDK.User, conversation: CometChatSDK.Conversation? = nil, seeded: Bool = false,
         now: @escaping () -> Date = Date.init,
         onPinnedMessage: ((CometChatSDK.BaseMessage) -> Void)? = nil) {
        _model = State(initialValue: UserDetailsViewModel(user: user, conversation: conversation, seeded: seeded,
                                                          now: now))
        self.onPinnedMessage = onPinnedMessage
    }

    private var colors: CometChatColorScheme { theme.colors(for: colorScheme) }
    private var type: CometChatTypography { theme.typography }
    private var user: CometChatSDK.User { model.user }

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                if let banner = model.banner {
                    // Android's blocked banner (`activity_user_details.xml:62-88`); v5 has none.
                    HStack(spacing: 16) {
                        Image(systemName: "info.circle").font(.title3).accessibilityHidden(true)
                        Text(verbatim: banner).font(type.bodyRegular)
                        Spacer(minLength: 0)
                    }
                    .foregroundStyle(colors.textPrimary)
                    .padding(8)
                    .background(colors.warning)
                }
                CometChatAvatar(title: user.name ?? "", url: user.avatar.flatMap(URL.init(string:)), size: 120,
                                backgroundColor: colors.extendedPrimary500, textColor: colors.white,
                                font: type.titleBold)
                    .cometChatImageSource(CometChatSharedImageSource())
                    .accessibilityHidden(true)
                    .padding(.top, 25)
                Text(verbatim: user.name ?? "")
                    .font(type.heading2Medium).foregroundStyle(colors.textPrimary)
                    .multilineTextAlignment(.center).lineLimit(3)
                    .padding(.top, 12).padding(.horizontal, 20)
                if let status = model.status {
                    Text(verbatim: status)
                        .font(type.caption1Regular).foregroundStyle(colors.textSecondary)
                        .padding(.top, 3)
                }
                if model.showsCallButtons {
                    HStack(spacing: 8) {
                        callTile(UserDetailsText.voice, symbol: "phone", kind: .voice, id: "voice")
                        callTile(UserDetailsText.video, symbol: "video", kind: .video, id: "video")
                    }
                    .frame(height: 75)
                    .padding(.horizontal, 60)
                    .padding(.top, 20)
                }
                Rectangle().fill(colors.strokeLight).frame(height: 2).padding(.top, 20)
                VStack(alignment: .leading, spacing: 20) {
                    row(UserDetailsText.pinnedMessages, symbol: "pin", color: colors.textPrimary,
                        tint: colors.iconTintPrimary, id: "pinned") { showsPinned = true }
                    if user.blockedByMe {
                        row(UserDetailsText.unblock, symbol: "nosign", color: colors.success, id: "unblock") {
                            confirming = .unblock
                        }
                    } else {
                        row(UserDetailsText.block, symbol: "nosign", color: colors.error, id: "block") {
                            confirming = .block
                        }
                    }
                    if model.conversation != nil {
                        row(UserDetailsText.deleteChat, symbol: "trash", color: colors.error, id: "deleteChat") {
                            confirming = .deleteChat
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 20).padding(.top, 20).padding(.bottom, 20)
            }
            .id(model.revision)
        }
        .background(colors.background1)
        .navigationTitle(UserDetailsText.title)
        .navigationBarTitleDisplayMode(.large)
        .toolbar(.visible, for: .navigationBar)
        .toolbar(.hidden, for: .tabBar)
        .task { await model.start() }
        .onDisappear { model.stop() }
        .navigationDestination(isPresented: $showsPinned) {
            CometChatSwiftUI.CometChatPinnedMessages(
                user: user,
                onMessageClick: { message in
                    showsPinned = false
                    onPinnedMessage?(message)
                },
                onBack: { showsPinned = false })
        }
        .alert(confirming?.title ?? "", isPresented: Binding(get: { confirming != nil },
                                                             set: { if !$0 { confirming = nil } }),
               presenting: confirming) { asked in
            Button(asked.confirm, role: .destructive) {
                Task { if let text = await model.act(asked) { toast = CometChatToastMessage(text) } }
            }
            Button("Cancel", role: .cancel) {}
        } message: { asked in
            Text(verbatim: asked.message)
        }
        .overlay { if model.isActing { ProgressView().controlSize(.large) } }
        .cometChatToast($toast)
    }

    /// v5's bordered tile (`UserDetailsViewController.swift:72-105`): the icon over its label. A tap
    /// places the call (``UserDetailsViewModel/call(_:)``).
    private func callTile(_ title: String, symbol: String, kind: CallKind, id: String) -> some View {
        Button {
            model.call(kind)
        } label: {
            VStack(spacing: 6) {
                Image(systemName: symbol).font(.system(size: UserDetailsText.tileIconSize))
                    .foregroundStyle(colors.primary)
                Text(verbatim: title).font(type.bodyRegular).foregroundStyle(colors.textSecondary)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(colors.strokeDefault, lineWidth: 1))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityAddTraits(.isButton)
    }

    /// v5's option row: the icon, 8 pt, the title, in Body regular.
    private func row(_ title: String, symbol: String, color: Color, tint: Color? = nil, id: String,
                     action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: symbol).font(.system(size: UserDetailsText.rowIconSize))
                    .foregroundStyle(tint ?? color)
                Text(verbatim: title).font(type.bodyRegular).foregroundStyle(color)
                Spacer(minLength: 0)
            }
            .frame(minHeight: 24)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }
}

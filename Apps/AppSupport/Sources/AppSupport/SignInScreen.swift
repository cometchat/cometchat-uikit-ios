import SwiftUI

/// v5's `LoginWithUidVC`: the wordmark, "Sign in to CometChat", the sample users
/// (`assets.cometchat.io/sampleapp/sampledata.json`, as v5 fetches them), "or", a UID field,
/// Continue, the way to the credentials screen, and the app language and Kit direction
/// (``AppPreferencesScreen``).
struct SignInScreen: View {
    let flow: AppFlow
    @State private var users: [SampleUser] = []
    @State private var selected: SampleUser?
    @State private var uid = ""
    @FocusState private var uidFocused: Bool

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                AppWordmark()
                    .frame(maxWidth: .infinity)
                    .padding(.top, 40)

                Text(AppSupportStrings.signInTitle)
                    .font(.title2.bold())
                    .foregroundStyle(AppTheme.textPrimary)
                    .frame(maxWidth: .infinity)

                VStack(alignment: .leading, spacing: 12) {
                    Text(AppSupportStrings.chooseSampleUser)
                        .font(.body)
                        .foregroundStyle(AppTheme.textPrimary)
                    if users.isEmpty {
                        HStack { Spacer(); ProgressView(); Spacer() }.frame(height: 80)
                    } else {
                        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 3), spacing: 12) {
                            ForEach(users) { user in
                                SampleUserCard(user: user, isSelected: selected == user) {
                                    selected = selected == user ? nil : user
                                    uid = ""
                                    uidFocused = false
                                }
                            }
                        }
                    }
                }

                HStack(spacing: 12) {
                    Rectangle().fill(AppTheme.border).frame(height: 1)
                    Text(AppSupportStrings.or).font(.footnote).foregroundStyle(AppTheme.textSecondary)
                    Rectangle().fill(AppTheme.border).frame(height: 1)
                }

                AppTextField(label: AppSupportStrings.uid, placeholder: AppSupportStrings.uidPlaceholder, text: $uid)
                    .focused($uidFocused)
                    .onChange(of: uid) { _, new in if !new.isEmpty { selected = nil } }
                    .accessibilityIdentifier("sample.signin.uid")

                if let error = flow.signInError {
                    Text(error).font(.footnote).foregroundStyle(.red)
                }

                AppPrimaryButton(title: AppSupportStrings.continue, isBusy: flow.isBusy) { signIn() }
                    .disabled(selected == nil && uid.trimmingCharacters(in: .whitespaces).isEmpty)
                    .accessibilityIdentifier("sample.signin.continue")

                HStack(spacing: 4) {
                    Text(AppSupportStrings.change).foregroundStyle(AppTheme.textPrimary)
                    Button(AppSupportStrings.credentialsTitle) { flow.changeCredentials() }
                        .foregroundStyle(AppTheme.primary)
                        .accessibilityIdentifier("sample.signin.credentials")
                }
                .font(.body)
                .frame(maxWidth: .infinity)

                AppPreferencesButton(preferences: flow.preferences)
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 32)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(AppTheme.background)
        .task { users = await SampleUser.fetch() }
    }

    private func signIn() {
        let chosen = selected?.uid ?? uid.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !chosen.isEmpty else { return }
        uidFocused = false
        Task { await flow.signIn(uid: chosen) }
    }
}

/// One of the sample users, from v5's JSON.
struct SampleUser: Identifiable, Equatable, Sendable {
    let uid: String
    let name: String
    let avatar: URL?
    var id: String { uid }

    /// v5's source, with the five users the JSON has always carried as the offline fallback.
    static func fetch() async -> [SampleUser] {
        if let url = URL(string: "https://assets.cometchat.io/sampleapp/sampledata.json"),
           let (data, _) = try? await URLSession.shared.data(from: url),
           let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           let users = json["users"] as? [[String: Any]] {
            let parsed = users.compactMap { user -> SampleUser? in
                guard let uid = user["uid"] as? String, let name = user["name"] as? String else { return nil }
                return SampleUser(uid: uid, name: name, avatar: (user["avatar"] as? String).flatMap(URL.init(string:)))
            }
            if !parsed.isEmpty { return parsed }
        }
        return (1...5).map { i in
            SampleUser(uid: "cometchat-uid-\(i)",
                       name: ["Andrew Joseph", "George Alan", "Nancy Grace", "Susan Marie", "John Paul"][i - 1],
                       avatar: nil)
        }
    }
}

/// v5's `SampleUserCVCell`: avatar, name, uid, outlined when selected.
struct SampleUserCard: View {
    let user: SampleUser
    let isSelected: Bool
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            VStack(spacing: 8) {
                AsyncImage(url: user.avatar) { image in
                    image.resizable().scaledToFill()
                } placeholder: {
                    ZStack {
                        AppTheme.extendedPrimary
                        Text(user.name.prefix(1)).font(.title3.bold()).foregroundStyle(AppTheme.primary)
                    }
                }
                .frame(width: 48, height: 48)
                .clipShape(Circle())
                Text(user.name)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(AppTheme.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Text(user.uid)
                    .font(.caption)
                    .foregroundStyle(AppTheme.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .padding(.vertical, 14)
            .padding(.horizontal, 6)
            .frame(maxWidth: .infinity)
            .background(isSelected ? AppTheme.extendedPrimary : AppTheme.background, in: RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12)
                .stroke(isSelected ? AppTheme.primary : AppTheme.border, lineWidth: 1))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("sample.signin.user.\(user.uid)")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

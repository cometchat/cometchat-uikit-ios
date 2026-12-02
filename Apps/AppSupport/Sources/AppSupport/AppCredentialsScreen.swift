import SwiftUI

/// v5's `ChangeAppCredentialsVC`: region, App ID, Auth Key, Continue. Shown on a device with no
/// credentials, and from the sign-in screen's "Change App Credentials".
struct AppCredentialsScreen: View {
    let flow: AppFlow
    @State private var region: String
    @State private var appID: String
    @State private var authKey: String
    @State private var problem: String?
    @State private var isSaving = false

    init(flow: AppFlow) {
        self.flow = flow
        let current = AppCredentials.stored ?? AppCredentials.fromBuild
        _region = State(initialValue: current?.region ?? "us")
        _appID = State(initialValue: current?.appID ?? "")
        _authKey = State(initialValue: current?.authKey ?? "")
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                AppWordmark()
                    .frame(maxWidth: .infinity)
                    .padding(.top, 40)

                Text("App Credentials")
                    .font(.title2.bold())
                    .foregroundStyle(AppTheme.textPrimary)

                VStack(alignment: .leading, spacing: 10) {
                    Text("Region").font(.subheadline).foregroundStyle(AppTheme.textSecondary)
                    HStack(spacing: 12) {
                        regionChoice("us", "US")
                        regionChoice("in", "India")
                        regionChoice("eu", "EU")
                    }
                }

                AppTextField(label: "App ID", placeholder: "Enter the app ID", text: $appID)
                    .accessibilityIdentifier("sample.credentials.appID")
                AppTextField(label: "Auth Key", placeholder: "Enter the auth key", text: $authKey)
                    .accessibilityIdentifier("sample.credentials.authKey")

                if let problem {
                    Text(problem).font(.footnote).foregroundStyle(.red)
                }

                AppPrimaryButton(title: "Continue", isBusy: isSaving) { save() }
                    .accessibilityIdentifier("sample.credentials.continue")

                if flow.canCancelCredentials {
                    Button("Cancel") { flow.cancelCredentials() }
                        .font(.body)
                        .foregroundStyle(AppTheme.primary)
                        .frame(maxWidth: .infinity)
                        .accessibilityIdentifier("sample.credentials.cancel")
                }

                Text("Find these in the CometChat dashboard, under your app's Credentials.")
                    .font(.footnote)
                    .foregroundStyle(AppTheme.textSecondary)
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 32)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(AppTheme.background)
    }

    private func regionChoice(_ value: String, _ title: String) -> some View {
        Button {
            region = value
        } label: {
            HStack(spacing: 6) {
                Image(systemName: region == value ? "largecircle.fill.circle" : "circle")
                    .foregroundStyle(region == value ? AppTheme.primary : AppTheme.textSecondary)
                Text(title).font(.body).foregroundStyle(AppTheme.textPrimary)
            }
            .padding(.vertical, 10)
            .padding(.horizontal, 12)
            .frame(maxWidth: .infinity)
            .background(AppTheme.background3, in: RoundedRectangle(cornerRadius: 10))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("sample.credentials.region.\(value)")
    }

    private func save() {
        let appID = appID.trimmingCharacters(in: .whitespacesAndNewlines)
        let authKey = authKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !appID.isEmpty else { problem = "The app ID is required."; return }
        guard !authKey.isEmpty else { problem = "The auth key is required."; return }
        problem = nil
        isSaving = true
        Task {
            await flow.saveCredentials(AppCredentials(appID: appID, region: region, authKey: authKey))
            isSaving = false
        }
    }
}

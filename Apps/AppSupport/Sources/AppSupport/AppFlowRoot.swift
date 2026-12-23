import SwiftUI
import UIKit
import CometChatCore

/// The flow's screens before the app's home: splash, app credentials, sign in, and the failure to
/// connect. `home` is the app's own screen once signed in.
///
/// A SwiftUI app shows this as its root. A UIKit app hosts it for every phase but `.home`, and
/// shows its own view controller for that one (``AppFlow/onPhaseChange``).
public struct AppFlowRoot<Home: View>: View {
    private let flow: AppFlow
    private let home: () -> Home

    public init(flow: AppFlow, @ViewBuilder home: @escaping () -> Home) {
        self.flow = flow
        self.home = home
    }

    public var body: some View {
        Group {
            switch flow.phase {
            case .starting:
                SplashScreen()
            case .credentials:
                AppCredentialsScreen(flow: flow)
            case .signIn:
                SignInScreen(flow: flow)
            case .home:
                home()
            case .failed(let message):
                ContentUnavailableView {
                    Label(AppSupportStrings.couldNotConnect, systemImage: "exclamationmark.triangle")
                } description: {
                    Text(message)
                } actions: {
                    Button(AppSupportStrings.changeCredentials) { flow.changeCredentials() }
                }
            }
        }
        .task { await flow.start() }
    }
}

extension AppFlowRoot where Home == EmptyView {
    /// The onboarding alone, for a UIKit app that shows its home itself.
    public init(flow: AppFlow) {
        self.init(flow: flow) { EmptyView() }
    }
}

/// Android master's `SplashScreen`: the wordmark while the SDK initialises and the session is
/// restored.
struct SplashScreen: View {
    var body: some View {
        VStack(spacing: 24) {
            AppWordmark()
            ProgressView()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(AppTheme.background)
        .accessibilityIdentifier("app.splash")
    }
}

// MARK: - The apps' look (v5's)

/// The Kit's default theme tokens as SwiftUI colours, for the apps' own screens. From Core's
/// palette, so the shared screens need neither toolkit.
@MainActor
public enum AppTheme {
    public static var primary: Color { color(.primary) }
    public static var background: Color { color(.background1) }
    public static var background2: Color { color(.background2) }
    public static var background3: Color { color(.background3) }
    public static var textPrimary: Color { color(.textPrimary) }
    public static var textSecondary: Color { color(.textSecondary) }
    public static var border: Color { Color(uiColor: .separator) }
    public static var extendedPrimary: Color { color(.extendedPrimary100) }

    private static func color(_ token: CometChatPalette.Token) -> Color {
        Color(uiColor: dynamicColor(token))
    }

    /// The token as a colour that follows light and dark. `nonisolated` on purpose: SwiftUI resolves
    /// a dynamic colour on its asynchronous render thread, and a provider closure written in this
    /// `@MainActor` type is main-actor isolated, which Swift 6 checks at the call and traps
    /// (`dispatch_assert_queue_fail`) — the crash on the sign-in screen when a sample user was tapped.
    /// Built here, the closure captures only the token.
    nonisolated static func dynamicColor(_ token: CometChatPalette.Token) -> UIColor {
        UIColor { traits in
            let c = CometChatPalette.color(token, traits.userInterfaceStyle == .dark ? .dark : .light)
            return UIColor(red: c.red, green: c.green, blue: c.blue, alpha: c.alpha)
        }
    }
}

/// v5's filled "Continue" button.
public struct AppPrimaryButton: View {
    let title: String
    var isBusy = false
    let action: () -> Void

    public init(title: String, isBusy: Bool = false, action: @escaping () -> Void) {
        self.title = title
        self.isBusy = isBusy
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            ZStack {
                Text(title).font(.headline).opacity(isBusy ? 0 : 1)
                if isBusy { ProgressView().tint(.white) }
            }
            .frame(maxWidth: .infinity)
            .frame(height: 50)
            .background(AppTheme.primary, in: RoundedRectangle(cornerRadius: 12))
            .foregroundStyle(.white)
        }
        .disabled(isBusy)
    }
}

/// v5's `CustomTextFiled`: a label and an outlined field.
public struct AppTextField: View {
    let label: String
    let placeholder: String
    @Binding var text: String
    var isSecure = false

    public init(label: String, placeholder: String, text: Binding<String>, isSecure: Bool = false) {
        self.label = label
        self.placeholder = placeholder
        _text = text
        self.isSecure = isSecure
    }

    public var body: some View {
        HStack(spacing: 12) {
            Text(label).font(.body).foregroundStyle(AppTheme.textPrimary).frame(width: 84, alignment: .leading)
            Group {
                if isSecure { SecureField(placeholder, text: $text) } else { TextField(placeholder, text: $text) }
            }
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            .font(.body)
        }
        .padding(.vertical, 12)
        .overlay(alignment: .bottom) { Rectangle().fill(AppTheme.border).frame(height: 1) }
    }
}

/// The wordmark v5 shows above its sign-in title.
public struct AppWordmark: View {
    public init() {}

    public var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "bubble.left.fill")
                .font(.title2)
                .foregroundStyle(.white)
                .frame(width: 34, height: 34)
                .background(AppTheme.textPrimary, in: RoundedRectangle(cornerRadius: 8))
            Text(verbatim: "comet") .font(.title2.weight(.regular)) + Text(verbatim: "chat").font(.title2.weight(.bold))
        }
        .foregroundStyle(AppTheme.textPrimary)
    }
}

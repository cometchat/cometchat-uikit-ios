import SwiftUI
import UIKit

/// The app language and the Kit direction (``AppPreferences``), as a sheet: from the sign-in and
/// credentials screens, and after sign-in from each app's home menu (``AppPreferencesMenuItem`` in
/// a SwiftUI one, ``menuAction(preferences:present:)`` in a UIKit one).
///
/// Picking a language that is not this launch's says to reopen the app: iOS reads the language once,
/// at launch. A Kit direction applies at once, to the Kit screens opened after it. The language
/// shown is read again whenever the screen appears or the app comes back to the foreground, so a
/// change made in iOS Settings shows.
public struct AppPreferencesScreen: View {
    private let preferences: AppPreferences
    @Environment(\.dismiss) private var dismiss
    @State private var reopenIn: String?

    public init(preferences: AppPreferences = .shared) {
        self.preferences = preferences
    }

    /// The screen for a UIKit app to present.
    public static func viewController(preferences: AppPreferences = .shared) -> UIViewController {
        UIHostingController(rootView: AppPreferencesScreen(preferences: preferences))
    }

    /// The globe, on every way in.
    static let symbol = "globe"
    /// The way in's accessibility identifier, the same before and after sign-in.
    static let openID = "app.preferences.open"

    /// The entry for a UIKit app's home menu: "Language & Direction" with the globe; picking it
    /// hands the screen (``viewController(preferences:)``) to `present`.
    public static func menuAction(preferences: AppPreferences = .shared,
                                  present: @escaping @MainActor (UIViewController) -> Void) -> UIAction {
        let action = UIAction(title: AppSupportStrings.preferencesTitle, image: UIImage(systemName: symbol)) { _ in
            present(viewController(preferences: preferences))
        }
        action.accessibilityIdentifier = openID
        return action
    }

    public var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker(selection: language) {
                        Text(AppSupportStrings.deviceLanguage)
                            .tag("")
                            .accessibilityIdentifier("app.preferences.language.device")
                        ForEach(AppPreferences.kitLocales, id: \.self) { code in
                            Text(verbatim: AppPreferences.displayName(of: code))
                                .tag(code)
                                .accessibilityIdentifier("app.preferences.language.\(code)")
                        }
                    } label: {
                        Text(AppSupportStrings.languageHeader)
                    }
                    .pickerStyle(.inline)
                    .labelsHidden()
                } header: {
                    Text(AppSupportStrings.languageHeader)
                } footer: {
                    Text(AppSupportStrings.languageFooter)
                }

                Section {
                    Picker(selection: direction) {
                        ForEach(AppPreferences.KitDirection.allCases) { choice in
                            Text(choice.title)
                                .tag(choice)
                                .accessibilityIdentifier("app.preferences.direction.\(choice.rawValue)")
                        }
                    } label: {
                        Text(AppSupportStrings.directionHeader)
                    }
                    .pickerStyle(.inline)
                    .labelsHidden()
                } header: {
                    Text(AppSupportStrings.directionHeader)
                } footer: {
                    Text(AppSupportStrings.directionFooter)
                }
            }
            .navigationTitle(AppSupportStrings.preferencesTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(AppSupportStrings.done) { dismiss() }
                        .accessibilityIdentifier("app.preferences.done")
                }
            }
            .alert(AppSupportStrings.restartTitle, isPresented: reopenAlert) {
                Button(AppSupportStrings.ok) { reopenIn = nil }
                    .accessibilityIdentifier("app.preferences.reopen.ok")
            } message: {
                Text(AppSupportStrings.restartMessage(language: reopenIn ?? ""))
            }
        }
        .accessibilityIdentifier("app.preferences")
        // iOS Settings › the app › Language may have changed the language since: the row shows
        // what is set now.
        .onAppear { preferences.refreshLanguage() }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.willEnterForegroundNotification)) { _ in
            preferences.refreshLanguage()
        }
    }

    /// `""` stands for the device's language: a picker's tag cannot be `nil`.
    private var language: Binding<String> {
        Binding(get: { preferences.language ?? "" }, set: { code in
            let picked = code.isEmpty ? nil : code
            if preferences.setLanguage(picked) {
                reopenIn = picked.map(AppPreferences.displayName(of:)) ?? AppSupportStrings.deviceLanguage
            }
        })
    }

    private var direction: Binding<AppPreferences.KitDirection> {
        Binding(get: { preferences.kitDirection }, set: { preferences.setKitDirection($0) })
    }

    private var reopenAlert: Binding<Bool> {
        Binding(get: { reopenIn != nil }, set: { if !$0 { reopenIn = nil } })
    }
}

/// The entry for a SwiftUI app's home menu: "Language & Direction" with the globe. A menu closes
/// as an entry is picked, so the sheet belongs to the menu: the entry sets `isPresented`, and the
/// `Menu` carries `.sheet(isPresented:) { AppPreferencesScreen(preferences:) }`.
public struct AppPreferencesMenuItem: View {
    let open: () -> Void

    public init(isPresented: Binding<Bool>) {
        open = { isPresented.wrappedValue = true }
    }

    public var body: some View {
        Button(AppSupportStrings.preferencesTitle, systemImage: AppPreferencesScreen.symbol, action: open)
            .accessibilityIdentifier(AppPreferencesScreen.openID)
    }
}

/// The way to ``AppPreferencesScreen`` on the screens before sign-in: a globe and "Language &
/// Direction".
struct AppPreferencesButton: View {
    let preferences: AppPreferences
    @State private var isShowing = false

    var body: some View {
        Button { isShowing = true } label: {
            Label(AppSupportStrings.preferencesTitle, systemImage: AppPreferencesScreen.symbol)
        }
        .font(.body)
        .foregroundStyle(AppTheme.primary)
        .frame(maxWidth: .infinity)
        .accessibilityIdentifier(AppPreferencesScreen.openID)
        .sheet(isPresented: $isShowing) { AppPreferencesScreen(preferences: preferences) }
    }
}

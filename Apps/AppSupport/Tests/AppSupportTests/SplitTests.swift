import Testing
import UIKit
import SwiftUI
import CometChatCore
@testable import AppSupport

// The iPad split's pieces (WS-13 step 2): the welcome screen's strings and colours, the UIKit
// host's v5 behaviour, the SwiftUI host's collapsed column. Regular and compact are the split's own
// trait collection, overridden — the same classic split decides by it on any device, so the
// iPhone SE that CI pins runs them honestly. The one case that needs an iPad's own width is
// `iPadTilesBesideTheSidebar`, enabled on an iPad destination only (CI_LOCAL_SIM_IPAD).

/// A detail screen that records what the split asked of its back button.
@MainActor
private final class Detail: UIViewController, SplitDetail {
    var showsSplitBack = true
}

/// The routes a test's split opened.
@MainActor
private final class Opened {
    var routes: [Int] = []
}

@MainActor
private struct Rig {
    let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 1024, height: 768))
    let home = UIViewController()
    let split: AppSplitViewController

    init(regular: Bool) {
        split = AppSplitViewController(primary: home)
        split.traitOverrides.horizontalSizeClass = regular ? .regular : .compact
        window.rootViewController = split
        window.isHidden = false
        settle()
    }

    func set(regular: Bool) {
        split.traitOverrides.horizontalSizeClass = regular ? .regular : .compact
        settle()
    }

    func settle() {
        split.updateTraitsIfNeeded()
        window.layoutIfNeeded()
    }

    var primary: [UIViewController] { split.primaryNavigationController.viewControllers }
    var secondary: [UIViewController] { split.secondaryNavigationController.viewControllers }
}

@Suite("iPad split — AppSupport", .serialized)
@MainActor
struct SplitTests {

    // MARK: - Strings

    private static let locales = ["ar", "de", "en", "en-GB", "es", "fr", "hi", "hu", "ja", "ko", "lt", "ms",
                                  "nl", "pt", "ru", "sv", "tr", "zh", "zh-TW"]

    @Test("The welcome screen's two strings are translated in the Kit's 19 locales")
    func stringsInEveryLocale() throws {
        let english = [AppSupportStrings.welcomeTitle, AppSupportStrings.welcomeSubtitle]
        #expect(english == ["Welcome to your Conversations",
                            "Select a chat from the list to start exploring your messages or begin a new conversation"])
        for locale in Self.locales {
            let path = try #require(AppSupportStrings.bundle.path(forResource: locale, ofType: "lproj"),
                                    "no \(locale).lproj in the bundle")
            let bundle = try #require(Bundle(path: path))
            for key in ["app_split_welcome_title", "app_split_welcome_subtitle"] {
                let value = bundle.localizedString(forKey: key, value: nil, table: "Localizable")
                #expect(value != key, "\(locale) has no \(key)")
                if !locale.hasPrefix("en") { #expect(!english.contains(value), "\(locale) \(key) is English") }
            }
        }
    }

    // MARK: - Welcome screens

    @Test("The UIKit welcome screen is v5's: symbol, bold 20 title, 14 subtitle, Core's colours in light and dark")
    func uikitWelcome() {
        let welcome = ConversationsWelcomeViewController()
        welcome.loadViewIfNeeded()
        #expect(welcome.titleLabel.text == AppSupportStrings.welcomeTitle)
        #expect(welcome.subtitleLabel.text == AppSupportStrings.welcomeSubtitle)
        #expect(welcome.titleLabel.font == .boldSystemFont(ofSize: 20))
        #expect(welcome.subtitleLabel.font == .systemFont(ofSize: 14))
        #expect(welcome.iconImageView.image != nil)
        for (style, mode) in [(UIUserInterfaceStyle.light, CometChatPalette.Mode.light), (.dark, .dark)] {
            let traits = UITraitCollection(userInterfaceStyle: style)
            #expect(close(welcome.view.backgroundColor, traits, CometChatPalette.color(.background1, mode)))
            #expect(close(welcome.titleLabel.textColor, traits, CometChatPalette.color(.textPrimary, mode)))
            #expect(close(welcome.subtitleLabel.textColor, traits, CometChatPalette.color(.textSecondary, mode)))
        }
    }

    // MARK: - UIKit host (v5 `SplitScreenViewController.swift`)

    @Test("Regular: a detail replaces the detail column, back hidden; the home's stack is untouched")
    func regularShowsBeside() {
        let rig = Rig(regular: true)
        #expect(!rig.split.isCollapsed)
        #expect(rig.secondary.first is ConversationsWelcomeViewController)
        let detail = Detail()
        rig.split.show(detail: detail)
        #expect(rig.secondary == [detail])
        #expect(detail.showsSplitBack == false)
        #expect(rig.primary == [rig.home])
    }

    @Test("Compact: a detail is pushed on the home's stack, back shown")
    func compactPushes() {
        let rig = Rig(regular: false)
        #expect(rig.split.isCollapsed)
        let detail = Detail()
        rig.split.show(detail: detail)
        #expect(rig.primary.last === detail)
        #expect(detail.showsSplitBack == true)
    }

    @Test("Collapsing with only the welcome screen drops it; the home stays alone")
    func collapseDropsWelcome() {
        let rig = Rig(regular: true)
        rig.set(regular: false)
        #expect(rig.split.isCollapsed)
        #expect(rig.primary == [rig.home])
    }

    @Test("Collapsing with a detail moves it onto the home's stack with its back button")
    func collapseMovesDetail() {
        let rig = Rig(regular: true)
        let detail = Detail()
        rig.split.show(detail: detail)
        rig.set(regular: false)
        #expect(rig.primary == [rig.home, detail])
        #expect(detail.showsSplitBack == true)
    }

    @Test("Expanding moves what was pushed to the detail column, back hidden (v5 :68-84)")
    func expandMovesDetail() {
        let rig = Rig(regular: false)
        let detail = Detail(), above = UIViewController()
        // A chat and a thread over it on the collapsed home's stack (set at once: `show(detail:)`
        // pushes with an animation, and a push made during it is dropped).
        detail.showsSplitBack = true
        rig.split.primaryNavigationController.setViewControllers([rig.home, detail, above], animated: false)
        rig.set(regular: true)
        #expect(!rig.split.isCollapsed)
        #expect(rig.primary == [rig.home])
        #expect(rig.secondary == [detail, above])
        #expect(detail.showsSplitBack == false)
    }

    @Test("Expanding with nothing pushed shows a fresh welcome screen")
    func expandShowsWelcome() {
        let rig = Rig(regular: false)
        rig.set(regular: true)
        #expect(rig.secondary.count == 1)
        #expect(rig.secondary.first is ConversationsWelcomeViewController)
    }

    @Test("iPad: the split tiles beside the sidebar in an iPad Pro 13\" window",
          .enabled { await MainActor.run { UIDevice.current.userInterfaceIdiom == .pad } })
    func iPadTilesBesideTheSidebar() throws {
        // A package's tests run with no app and no window scene to take a screen from: the window is
        // an iPad Pro 13" in portrait, on an iPad, where the split decides by its own width.
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 1032, height: 1376))
        let split = AppSplitViewController(primary: UIViewController())
        window.rootViewController = split
        window.isHidden = false
        window.layoutIfNeeded()
        #expect(!split.isCollapsed)
        #expect(split.displayMode == .oneBesideSecondary)
        let primary = try #require(split.primaryNavigationController.view)
        let welcome = try #require(split.secondaryNavigationController.topViewController?.view)
        // On iOS 26 the sidebar floats over the detail column, whose frame runs under it; "beside"
        // is the detail's leading safe area, which starts where the sidebar ends.
        let content = welcome.convert(welcome.safeAreaLayoutGuide.layoutFrame, to: window)
        let sidebarEnd = primary.convert(primary.bounds, to: window).maxX
        #expect(content.minX >= sidebarEnd - 1,
                "the detail's content starts where the sidebar ends — beside it, not under it")
        // …and the welcome screen lays its words out in that area, not under the sidebar.
        let title = try #require((split.secondaryNavigationController.topViewController as? ConversationsWelcomeViewController)?.subtitleLabel)
        #expect(title.convert(title.bounds, to: window).minX >= sidebarEnd - 1)
        window.isHidden = true
    }

    // MARK: - SwiftUI host

    @Test("Collapsed, the SwiftUI split shows the detail while something is selected, else the home")
    func compactColumn() {
        #expect(AppSplitView<Int, EmptyView, EmptyView>.compactColumn(for: 3) == .detail)
        #expect(AppSplitView<Int, EmptyView, EmptyView>.compactColumn(for: nil) == .sidebar)
    }

    @Test("The SwiftUI split leaves the detail only on back while collapsed, never on a pop beside the sidebar")
    func leavesDetail() {
        typealias Split = AppSplitView<Int, EmptyView, EmptyView>
        // Collapsed: back from the detail's root returns to the home.
        #expect(Split.leavesDetail(.sidebar, sizeClass: .compact))
        // Beside the sidebar: the write a pop in the detail column's stack makes (ENG-57546).
        #expect(!Split.leavesDetail(.sidebar, sizeClass: .regular))
        #expect(!Split.leavesDetail(.sidebar, sizeClass: nil))
        #expect(!Split.leavesDetail(.detail, sizeClass: .compact))
        #expect(!Split.leavesDetail(.detail, sizeClass: .regular))
        #expect(!Split.leavesDetail(.content, sizeClass: .compact))
    }

    @Test("Outside a split a detail shows its back button")
    func backOutsideASplit() {
        #expect(EnvironmentValues().appSplitShowsBack == true)
    }

    // MARK: - Routing

    @Test("showDetail from the home's stack: beside it when regular, pushed on it when compact")
    func showDetailInTheSplit() {
        let regular = Rig(regular: true), beside = Detail()
        regular.split.primaryNavigationController.showDetail(beside)
        regular.settle()
        #expect(regular.secondary.count == 1 && regular.secondary.first === beside)
        #expect(regular.primary.count == 1)
        #expect(beside.showsSplitBack == false)

        let compact = Rig(regular: false), pushed = Detail()
        compact.split.primaryNavigationController.showDetail(pushed)
        compact.settle()
        #expect(compact.primary.last === pushed)
        #expect(pushed.showsSplitBack == true)
    }

    @Test("showDetail outside a split pushes on its own stack — every iPhone")
    func showDetailOutsideASplit() {
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
        let stack = UINavigationController(rootViewController: UIViewController())
        window.rootViewController = stack
        window.isHidden = false
        let detail = UIViewController()
        stack.showDetail(detail)
        #expect(stack.viewControllers.count == 2 && stack.viewControllers.last === detail)
        window.isHidden = true
    }

    @Test("splitDetail opens its own route type only; a destination of another route type, or none, pushes")
    func splitDetailRoutes() {
        let opened = Opened()
        let opener = SplitDetailOpener { (route: Int) in opened.routes.append(route) }
        #expect(SplitDestination<String, Int, EmptyView>.split(opener) != nil)
        #expect(SplitDestination<String, String, EmptyView>.split(opener) == nil)
        #expect(SplitDestination<String, Int, EmptyView>.split(nil) == nil)
        #expect(EnvironmentValues().splitDetailOpener == nil)
        opener(3)
        opener("not a route")
        #expect(opened.routes == [3])
    }

    /// `color` in `traits` is the token's value, to a 255th.
    private func close(_ color: UIColor?, _ traits: UITraitCollection, _ token: CometChatPalette.RGBA) -> Bool {
        guard let resolved = color?.resolvedColor(with: traits) else { return false }
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        guard resolved.getRed(&r, green: &g, blue: &b, alpha: &a) else { return false }
        return zip([r, g, b, a].map(Double.init), [token.red, token.green, token.blue, token.alpha])
            .allSatisfy { abs($0 - $1) < 1.0 / 255 }
    }
}

// The system's edge-swipe back where a screen hides the navigation bar (ENG-40950): it starts only
// with a screen to go back to and never while the stack moves, so a swipe at the root or during a
// push cannot freeze it.
@MainActor
@Suite("Edge swipe back")
struct EdgeSwipeBackTests {

    @Test func theRuleIsFalseAtTheRootFalseWhileMovingTrueOtherwise() {
        #expect(!EdgeSwipeBack.allows(depth: 0, isTransitioning: false))
        #expect(!EdgeSwipeBack.allows(depth: 1, isTransitioning: false))
        #expect(!EdgeSwipeBack.allows(depth: 2, isTransitioning: true))
        #expect(EdgeSwipeBack.allows(depth: 2, isTransitioning: false))
        #expect(EdgeSwipeBack.allows(depth: 5, isTransitioning: false))
    }

    @Test func aNavigationControllerOwnsTheSystemGestureAndAnswersByItsDepth() {
        let navigation = EdgeSwipeNavigationController(rootViewController: UIViewController())
        navigation.setNavigationBarHidden(true, animated: false)
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
        window.rootViewController = navigation
        window.isHidden = false
        let gesture = try! #require(navigation.interactivePopGestureRecognizer)
        let delegate = try! #require(gesture.delegate)
        #expect(delegate is EdgeSwipeBack)
        #expect(delegate.gestureRecognizerShouldBegin?(gesture) == false)
        navigation.pushViewController(UIViewController(), animated: false)
        #expect(gesture.delegate === delegate, "UIKit gave the gesture its own delegate back on a push")
        #expect(delegate.gestureRecognizerShouldBegin?(gesture) == true)
        navigation.popViewController(animated: false)
        #expect(gesture.delegate === delegate)
        #expect(delegate.gestureRecognizerShouldBegin?(gesture) == false)
    }

    /// Lets UIKit finish the appearance callbacks of a push or pop, up to a second.
    private func waitFor(_ condition: () -> Bool) {
        let end = Date().addingTimeInterval(1)
        while !condition(), Date() < end { RunLoop.main.run(until: Date().addingTimeInterval(0.01)) }
    }

    @Test func theAnchorTakesTheDelegateWhileShownAndGivesItBack() {
        let navigation = UINavigationController(rootViewController: UIViewController())
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
        window.rootViewController = navigation
        window.isHidden = false
        let gesture = try! #require(navigation.interactivePopGestureRecognizer)
        let original = gesture.delegate
        navigation.pushViewController(EdgeSwipeBackAnchorController(), animated: false)
        waitFor { gesture.delegate is EdgeSwipeBack }
        #expect(gesture.delegate is EdgeSwipeBack)
        navigation.pushViewController(UIViewController(), animated: false)
        waitFor { !(gesture.delegate is EdgeSwipeBack) }
        #expect(gesture.delegate === original)
    }

    /// A cancelled swipe brings the screen back with `viewDidAppear` and no `viewDidDisappear`
    /// first; the delegate to give back must still be the one that was there before the screen.
    /// Without the guard in `viewDidAppear` the second call keeps our own delegate as the one to
    /// restore, and leaving the screen sets the gesture's delegate to nil — an active gesture at a root.
    @Test func aCancelledSwipeDoesNotLoseTheOriginalDelegate() {
        let navigation = UINavigationController(rootViewController: UIViewController())
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
        window.rootViewController = navigation
        window.isHidden = false
        let gesture = try! #require(navigation.interactivePopGestureRecognizer)
        let original = gesture.delegate
        let anchor = EdgeSwipeBackAnchorController()
        navigation.pushViewController(anchor, animated: false)
        waitFor { gesture.delegate is EdgeSwipeBack }
        #expect(gesture.delegate is EdgeSwipeBack)
        anchor.viewDidAppear(false)
        anchor.viewDidAppear(false)
        #expect(gesture.delegate is EdgeSwipeBack)
        navigation.pushViewController(UIViewController(), animated: false)
        waitFor { !(gesture.delegate is EdgeSwipeBack) }
        #expect(gesture.delegate != nil)
        #expect(gesture.delegate === original)
    }
}

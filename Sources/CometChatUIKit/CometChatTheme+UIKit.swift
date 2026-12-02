import UIKit
import CometChatCore

/// UIKit-side theme.
///
/// The SwiftUI toolkit resolves `CometChatTheme` through `@Environment`. A view
/// controller has no environment, so the UIKit toolkit takes the same tokens as
/// plain `UIColor`/`UIFont` — the types a UIKit developer already styles with,
/// and the types `UIAppearance` can carry.
///
/// Not a bridge over the SwiftUI theme — the toolkits never import each other — but both
/// read **one table** in Core (appearance spec §1–§2, decision A5): every colour is
/// `CometChatPalette`'s and every font `CometChatTypeScale`'s, so the two toolkits cannot
/// drift. No iOS system colour: each is a light / dark pair from the table, resolved by the
/// view's trait collection.
///
/// As v5's `CometChatTheme`: a token defined by reference (`background1` → `neutral50`)
/// follows its reference until it is set, so setting a neutral moves every token built on
/// it; the `extendedPrimary` ramp follows `primary` (§1.2); a font is v5's size scaled for
/// the app's current Dynamic Type size (uncapped, spec §2), until it is set.
@objc(CometChatUIKitTheme)
@MainActor
public class CometChatUIKitTheme: NSObject {

    @objc public static let shared = CometChatUIKitTheme()

    /// Whether chrome may be Liquid Glass. `.glass` by default, as on the SwiftUI
    /// side, so the fallback design stays reachable on modern hardware; Core's
    /// `GlassRendering` still decides per device.
    public var renderPath: RenderPath = .glass

    private var colorOverrides: [CometChatPalette.Token: UIColor] = [:]
    private var fontOverrides: [CometChatTypeScale.Token: UIFont] = [:]
    /// The dynamic colour built for each unset token, so every read returns the same
    /// instance (`view.color == theme.token` holds whatever the order of reads). Emptied
    /// whenever a colour is set: a reference or a ramp step may be built on it.
    private var resolvedColors: [CometChatPalette.Token: UIColor] = [:]

    // MARK: - Resolution

    /// The token's colour: what was set, else the table's — a reference followed through
    /// this theme, a ramp step mixed from this theme's `primary`.
    func color(_ token: CometChatPalette.Token) -> UIColor {
        if let set = colorOverrides[token] { return set }
        if let built = resolvedColors[token] { return built }
        let built = buildColor(token)
        resolvedColors[token] = built
        return built
    }

    private func buildColor(_ token: CometChatPalette.Token) -> UIColor {
        switch CometChatPalette.definition(of: token) {
        case .fixed(let pair):
            return Self.dynamic(pair)
        case .reference(let other):
            return color(other)
        case .ramp(let light, let dark):
            return Self.ramp(primary: color(.primary), light: light, dark: dark)
        }
    }

    func setColor(_ color: UIColor, _ token: CometChatPalette.Token) {
        colorOverrides[token] = color
        resolvedColors.removeAll()
    }

    /// The token's font: what was set, else the type scale's at the app's current size.
    func font(_ token: CometChatTypeScale.Token) -> UIFont {
        fontOverrides[token] ?? CometChatTypeScale.scaledFont(token)
    }

    func setFont(_ font: UIFont, _ token: CometChatTypeScale.Token) { fontOverrides[token] = font }

    /// Derives the palette from one brand colour, as v5 does on every `primaryColor` set
    /// (Theme:23-25, 495-535): `primary` and every token on it, and the `extendedPrimary` ramp
    /// recomputed from it (§1.2) — mirroring the SwiftUI `.derived(primary:isDark:)`.
    @objc public func setBrandColor(_ color: UIColor) {
        primary = color
        for token in CometChatPalette.Token.ramp { colorOverrides[token] = nil }
        resolvedColors.removeAll()
    }

    // MARK: - Colour tokens (§1.1)

    // Brand
    @objc public var primary: UIColor {
        get { color(.primary) }
        set { setColor(newValue, .primary) }
    }
    @objc public var extendedPrimary50: UIColor {
        get { color(.extendedPrimary50) }
        set { setColor(newValue, .extendedPrimary50) }
    }
    @objc public var extendedPrimary100: UIColor {
        get { color(.extendedPrimary100) }
        set { setColor(newValue, .extendedPrimary100) }
    }
    @objc public var extendedPrimary200: UIColor {
        get { color(.extendedPrimary200) }
        set { setColor(newValue, .extendedPrimary200) }
    }
    @objc public var extendedPrimary300: UIColor {
        get { color(.extendedPrimary300) }
        set { setColor(newValue, .extendedPrimary300) }
    }
    @objc public var extendedPrimary400: UIColor {
        get { color(.extendedPrimary400) }
        set { setColor(newValue, .extendedPrimary400) }
    }
    @objc public var extendedPrimary500: UIColor {
        get { color(.extendedPrimary500) }
        set { setColor(newValue, .extendedPrimary500) }
    }
    @objc public var extendedPrimary600: UIColor {
        get { color(.extendedPrimary600) }
        set { setColor(newValue, .extendedPrimary600) }
    }
    @objc public var extendedPrimary700: UIColor {
        get { color(.extendedPrimary700) }
        set { setColor(newValue, .extendedPrimary700) }
    }
    @objc public var extendedPrimary800: UIColor {
        get { color(.extendedPrimary800) }
        set { setColor(newValue, .extendedPrimary800) }
    }
    @objc public var extendedPrimary900: UIColor {
        get { color(.extendedPrimary900) }
        set { setColor(newValue, .extendedPrimary900) }
    }

    // Neutrals
    @objc public var neutral50: UIColor {
        get { color(.neutral50) }
        set { setColor(newValue, .neutral50) }
    }
    @objc public var neutral100: UIColor {
        get { color(.neutral100) }
        set { setColor(newValue, .neutral100) }
    }
    @objc public var neutral200: UIColor {
        get { color(.neutral200) }
        set { setColor(newValue, .neutral200) }
    }
    @objc public var neutral300: UIColor {
        get { color(.neutral300) }
        set { setColor(newValue, .neutral300) }
    }
    @objc public var neutral400: UIColor {
        get { color(.neutral400) }
        set { setColor(newValue, .neutral400) }
    }
    @objc public var neutral500: UIColor {
        get { color(.neutral500) }
        set { setColor(newValue, .neutral500) }
    }
    @objc public var neutral600: UIColor {
        get { color(.neutral600) }
        set { setColor(newValue, .neutral600) }
    }
    @objc public var neutral700: UIColor {
        get { color(.neutral700) }
        set { setColor(newValue, .neutral700) }
    }
    @objc public var neutral800: UIColor {
        get { color(.neutral800) }
        set { setColor(newValue, .neutral800) }
    }
    @objc public var neutral900: UIColor {
        get { color(.neutral900) }
        set { setColor(newValue, .neutral900) }
    }

    // Semantic
    @objc public var info: UIColor {
        get { color(.info) }
        set { setColor(newValue, .info) }
    }
    @objc public var success: UIColor {
        get { color(.success) }
        set { setColor(newValue, .success) }
    }
    @objc public var warning: UIColor {
        get { color(.warning) }
        set { setColor(newValue, .warning) }
    }
    @objc public var error: UIColor {
        get { color(.error) }
        set { setColor(newValue, .error) }
    }
    @objc public var messageRead: UIColor {
        get { color(.messageRead) }
        set { setColor(newValue, .messageRead) }
    }

    // Surfaces and strokes
    @objc public var background1: UIColor {
        get { color(.background1) }
        set { setColor(newValue, .background1) }
    }
    @objc public var background2: UIColor {
        get { color(.background2) }
        set { setColor(newValue, .background2) }
    }
    @objc public var background3: UIColor {
        get { color(.background3) }
        set { setColor(newValue, .background3) }
    }
    @objc public var background4: UIColor {
        get { color(.background4) }
        set { setColor(newValue, .background4) }
    }
    @objc public var strokeDefault: UIColor {
        get { color(.strokeDefault) }
        set { setColor(newValue, .strokeDefault) }
    }
    @objc public var strokeLight: UIColor {
        get { color(.strokeLight) }
        set { setColor(newValue, .strokeLight) }
    }
    @objc public var strokeDark: UIColor {
        get { color(.strokeDark) }
        set { setColor(newValue, .strokeDark) }
    }
    @objc public var strokeHighlight: UIColor {
        get { color(.strokeHighlight) }
        set { setColor(newValue, .strokeHighlight) }
    }

    // Content
    @objc public var textPrimary: UIColor {
        get { color(.textPrimary) }
        set { setColor(newValue, .textPrimary) }
    }
    @objc public var textSecondary: UIColor {
        get { color(.textSecondary) }
        set { setColor(newValue, .textSecondary) }
    }
    @objc public var textTertiary: UIColor {
        get { color(.textTertiary) }
        set { setColor(newValue, .textTertiary) }
    }
    @objc public var textDisabled: UIColor {
        get { color(.textDisabled) }
        set { setColor(newValue, .textDisabled) }
    }
    @objc public var textWhite: UIColor {
        get { color(.textWhite) }
        set { setColor(newValue, .textWhite) }
    }
    @objc public var textHighlight: UIColor {
        get { color(.textHighlight) }
        set { setColor(newValue, .textHighlight) }
    }
    @objc public var iconTintPrimary: UIColor {
        get { color(.iconTintPrimary) }
        set { setColor(newValue, .iconTintPrimary) }
    }
    @objc public var iconTintSecondary: UIColor {
        get { color(.iconTintSecondary) }
        set { setColor(newValue, .iconTintSecondary) }
    }
    @objc public var iconTintTertiary: UIColor {
        get { color(.iconTintTertiary) }
        set { setColor(newValue, .iconTintTertiary) }
    }
    @objc public var iconTintWhite: UIColor {
        get { color(.iconTintWhite) }
        set { setColor(newValue, .iconTintWhite) }
    }
    @objc public var iconTintHighlight: UIColor {
        get { color(.iconTintHighlight) }
        set { setColor(newValue, .iconTintHighlight) }
    }

    // Controls
    @objc public var primaryButtonBackground: UIColor {
        get { color(.primaryButtonBackground) }
        set { setColor(newValue, .primaryButtonBackground) }
    }
    @objc public var primaryButtonIconTint: UIColor {
        get { color(.primaryButtonIconTint) }
        set { setColor(newValue, .primaryButtonIconTint) }
    }
    @objc public var primaryButtonText: UIColor {
        get { color(.primaryButtonText) }
        set { setColor(newValue, .primaryButtonText) }
    }
    @objc public var secondaryButtonBackground: UIColor {
        get { color(.secondaryButtonBackground) }
        set { setColor(newValue, .secondaryButtonBackground) }
    }
    @objc public var secondaryButtonIconTint: UIColor {
        get { color(.secondaryButtonIconTint) }
        set { setColor(newValue, .secondaryButtonIconTint) }
    }
    @objc public var secondaryButtonText: UIColor {
        get { color(.secondaryButtonText) }
        set { setColor(newValue, .secondaryButtonText) }
    }
    @objc public var linkButton: UIColor {
        get { color(.linkButton) }
        set { setColor(newValue, .linkButton) }
    }
    @objc public var fabButtonBackground: UIColor {
        get { color(.fabButtonBackground) }
        set { setColor(newValue, .fabButtonBackground) }
    }
    @objc public var fabButtonIconTint: UIColor {
        get { color(.fabButtonIconTint) }
        set { setColor(newValue, .fabButtonIconTint) }
    }
    @objc public var white: UIColor {
        get { color(.white) }
        set { setColor(newValue, .white) }
    }
    @objc public var black: UIColor {
        get { color(.black) }
        set { setColor(newValue, .black) }
    }

    // MARK: - Type tokens (§2)

    @objc public var titleBold: UIFont {
        get { font(.titleBold) }
        set { setFont(newValue, .titleBold) }
    }
    @objc public var titleMedium: UIFont {
        get { font(.titleMedium) }
        set { setFont(newValue, .titleMedium) }
    }
    @objc public var titleRegular: UIFont {
        get { font(.titleRegular) }
        set { setFont(newValue, .titleRegular) }
    }
    @objc public var heading1Bold: UIFont {
        get { font(.heading1Bold) }
        set { setFont(newValue, .heading1Bold) }
    }
    @objc public var heading1Medium: UIFont {
        get { font(.heading1Medium) }
        set { setFont(newValue, .heading1Medium) }
    }
    @objc public var heading1Regular: UIFont {
        get { font(.heading1Regular) }
        set { setFont(newValue, .heading1Regular) }
    }
    @objc public var heading2Bold: UIFont {
        get { font(.heading2Bold) }
        set { setFont(newValue, .heading2Bold) }
    }
    @objc public var heading2Medium: UIFont {
        get { font(.heading2Medium) }
        set { setFont(newValue, .heading2Medium) }
    }
    @objc public var heading2Regular: UIFont {
        get { font(.heading2Regular) }
        set { setFont(newValue, .heading2Regular) }
    }
    @objc public var heading3Bold: UIFont {
        get { font(.heading3Bold) }
        set { setFont(newValue, .heading3Bold) }
    }
    @objc public var heading3Medium: UIFont {
        get { font(.heading3Medium) }
        set { setFont(newValue, .heading3Medium) }
    }
    @objc public var heading3Regular: UIFont {
        get { font(.heading3Regular) }
        set { setFont(newValue, .heading3Regular) }
    }
    @objc public var heading4Bold: UIFont {
        get { font(.heading4Bold) }
        set { setFont(newValue, .heading4Bold) }
    }
    @objc public var heading4Medium: UIFont {
        get { font(.heading4Medium) }
        set { setFont(newValue, .heading4Medium) }
    }
    @objc public var heading4Regular: UIFont {
        get { font(.heading4Regular) }
        set { setFont(newValue, .heading4Regular) }
    }
    @objc public var bodyBold: UIFont {
        get { font(.bodyBold) }
        set { setFont(newValue, .bodyBold) }
    }
    @objc public var bodyMedium: UIFont {
        get { font(.bodyMedium) }
        set { setFont(newValue, .bodyMedium) }
    }
    @objc public var bodyRegular: UIFont {
        get { font(.bodyRegular) }
        set { setFont(newValue, .bodyRegular) }
    }
    @objc public var caption1Bold: UIFont {
        get { font(.caption1Bold) }
        set { setFont(newValue, .caption1Bold) }
    }
    @objc public var caption1Medium: UIFont {
        get { font(.caption1Medium) }
        set { setFont(newValue, .caption1Medium) }
    }
    @objc public var caption1Regular: UIFont {
        get { font(.caption1Regular) }
        set { setFont(newValue, .caption1Regular) }
    }
    @objc public var caption2Bold: UIFont {
        get { font(.caption2Bold) }
        set { setFont(newValue, .caption2Bold) }
    }
    @objc public var caption2Medium: UIFont {
        get { font(.caption2Medium) }
        set { setFont(newValue, .caption2Medium) }
    }
    @objc public var caption2Regular: UIFont {
        get { font(.caption2Regular) }
        set { setFont(newValue, .caption2Regular) }
    }
    @objc public var buttonBold: UIFont {
        get { font(.buttonBold) }
        set { setFont(newValue, .buttonBold) }
    }
    @objc public var buttonMedium: UIFont {
        get { font(.buttonMedium) }
        set { setFont(newValue, .buttonMedium) }
    }
    @objc public var buttonRegular: UIFont {
        get { font(.buttonRegular) }
        set { setFont(newValue, .buttonRegular) }
    }
    @objc public var linkRegular: UIFont {
        get { font(.linkRegular) }
        set { setFont(newValue, .linkRegular) }
    }

    // MARK: - Conversion

    // The dynamic providers below are built in `nonisolated` functions on purpose. UIKit and
    // SwiftUI resolve a dynamic colour on whichever thread renders — SwiftUI's asynchronous
    // render thread among them — and a provider closure written inside this `@MainActor` type
    // inherits main-actor isolation, which Swift 6 checks at the call and traps
    // (`dispatch_assert_queue`). Built here, the closures are isolation-free and capture only
    // colours.

    nonisolated static func dynamic(_ pair: CometChatPalette.Pair) -> UIColor {
        let light = uiColor(pair.light), dark = uiColor(pair.dark)
        if light == dark { return light }
        return UIColor { $0.userInterfaceStyle == .dark ? dark : light }
    }

    /// Two colours chosen by the trait, each resolved for it: a screen's light and dark fallback
    /// backgrounds, which are themselves tokens an integrator may override. Built here, not where
    /// the colours are read, because those places are `@MainActor` and a provider closure written
    /// there is main-actor isolated — which traps when SwiftUI's render thread resolves it.
    nonisolated static func adaptive(light: UIColor, dark: UIColor) -> UIColor {
        UIColor { $0.userInterfaceStyle == .dark ? dark.resolvedColor(with: $0) : light.resolvedColor(with: $0) }
    }

    /// An `extendedPrimary` step: `primary` resolved for the trait, mixed toward the step.
    nonisolated static func ramp(primary: UIColor, light: CometChatPalette.RampStep,
                                 dark: CometChatPalette.RampStep) -> UIColor {
        UIColor { trait in
            let step = trait.userInterfaceStyle == .dark ? dark : light
            let base = rgba(primary.resolvedColor(with: trait))
            return uiColor(base.mixed(toward: step.toward, amount: step.amount))
        }
    }

    nonisolated static func uiColor(_ c: CometChatPalette.RGBA) -> UIColor {
        UIColor(red: CGFloat(c.red), green: CGFloat(c.green), blue: CGFloat(c.blue), alpha: CGFloat(c.alpha))
    }

    nonisolated static func rgba(_ color: UIColor) -> CometChatPalette.RGBA {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        color.getRed(&r, green: &g, blue: &b, alpha: &a)
        return CometChatPalette.RGBA(red: Double(r), green: Double(g), blue: Double(b), alpha: Double(a))
    }
}

extension CometChatUIKitTheme {
    /// The no-image avatar's disc, the same for every avatar in the Kit — users and groups
    /// alike. v5's `AvatarStyle` (`AvatarStyle.swift:12-27`: `extendedPrimaryColor500`) and
    /// Android's `CometChatAvatarStyle` (`CometChatAvatarStyle.kt:98-102`). A component
    /// chooses only its initials' font; v5 lowers it per component (Users: Heading3 bold).
    ///
    /// One place, because each cell resolving its own let the Conversations, Users, Search,
    /// Saved Messages and Message Header avatars drift to a pale `extendedPrimary100` with
    /// `primary` initials while groups stayed right (bug bash 1, #13). The SwiftUI toolkit
    /// reads the same two tokens (`CometChatColorScheme.avatarFallbackBackground`).
    var avatarFallbackBackground: UIColor { extendedPrimary500 }
    /// The no-image avatar's initials: white (v5 `CometChatTheme.white`; Android
    /// `primaryButtonIconTint`, `CometChatAvatarStyle.kt:121-124`).
    var avatarFallbackText: UIColor { white }

    /// v5's `ReceiptStyle` tints (`ReceiptStyle.swift:18-22`), the default for every receipt in the
    /// Kit: `iconTintSecondary` for wait, sent and delivered, `messageRead` for read. The error
    /// art (`ReceiptState.art`) draws its own red, so its tint changes nothing.
    func receiptTint(_ state: ReceiptState) -> UIColor {
        state == .read ? messageRead : iconTintSecondary
    }
}

extension UIFont {
    func bold() -> UIFont {
        guard let d = fontDescriptor.withSymbolicTraits(.traitBold) else { return self }
        return UIFont(descriptor: d, size: 0)
    }
}

import SwiftUI
import os

// Theme = three token sets, matching Android's CometChatTheme exactly:
// colorScheme (56) · typography (28) · shapes (5). Colours and fonts come from Core's one
// table (`CometChatPalette`, `CometChatTypeScale`), which the UIKit theme reads too.
//
// Carried as an Environment VALUE, never statics: the gallery renders two themes
// side by side in one process, which process-global state makes impossible.

// MARK: - Colour scheme (56 tokens, Android-named)

public struct CometChatColorScheme: Equatable, Sendable {
    // Brand ramp
    public var primary: Color
    public var extendedPrimary50, extendedPrimary100, extendedPrimary200: Color
    public var extendedPrimary300, extendedPrimary400, extendedPrimary500: Color
    public var extendedPrimary600, extendedPrimary700, extendedPrimary800, extendedPrimary900: Color
    // Neutral ramp
    public var neutral50, neutral100, neutral200, neutral300, neutral400: Color
    public var neutral500, neutral600, neutral700, neutral800, neutral900: Color
    // Semantic
    public var info, success, warning, error, messageRead: Color
    // Surfaces
    public var background1, background2, background3, background4: Color
    public var strokeDefault, strokeLight, strokeDark, strokeHighlight: Color
    // Content
    public var textPrimary, textSecondary, textTertiary, textDisabled, textWhite, textHighlight: Color
    public var iconTintPrimary, iconTintSecondary, iconTintTertiary, iconTintWhite, iconTintHighlight: Color
    // Controls
    public var primaryButtonBackground, primaryButtonIconTint, primaryButtonText: Color
    public var secondaryButtonBackground, secondaryButtonIconTint, secondaryButtonText: Color
    public var linkButton, fabButtonBackground, fabButtonIconTint: Color
    public var white, black: Color

    /// Derivation is the API people actually use — nobody writes a 56-colour
    /// initializer. Every value comes from Core's one table, `CometChatPalette` (appearance
    /// spec §1, read by the UIKit theme too): the neutrals and semantic colours are v5's
    /// fixed hex, the `extendedPrimary` ramp is v5's mix of `primary` (§1.2), and every other
    /// token is the token it references, resolved from `primary` where it is one. Per-token
    /// override stays available on the result.
    public static func derived(primary: Color, isDark: Bool) -> CometChatColorScheme {
        let mode: CometChatPalette.Mode = isDark ? .dark : .light
        let base = Self.rgba(primary, isDark: isDark)
        func c(_ token: CometChatPalette.Token) -> Color {
            // A token that is the primary stays the caller's `Color`, untouched.
            if Self.resolvesToPrimary(token) { return primary }
            return Self.color(CometChatPalette.color(token, mode, primary: base))
        }
        return CometChatColorScheme(
            primary: primary,
            extendedPrimary50: c(.extendedPrimary50), extendedPrimary100: c(.extendedPrimary100),
            extendedPrimary200: c(.extendedPrimary200), extendedPrimary300: c(.extendedPrimary300),
            extendedPrimary400: c(.extendedPrimary400), extendedPrimary500: c(.extendedPrimary500),
            extendedPrimary600: c(.extendedPrimary600), extendedPrimary700: c(.extendedPrimary700),
            extendedPrimary800: c(.extendedPrimary800), extendedPrimary900: c(.extendedPrimary900),
            neutral50: c(.neutral50), neutral100: c(.neutral100), neutral200: c(.neutral200),
            neutral300: c(.neutral300), neutral400: c(.neutral400), neutral500: c(.neutral500),
            neutral600: c(.neutral600), neutral700: c(.neutral700), neutral800: c(.neutral800),
            neutral900: c(.neutral900),
            info: c(.info), success: c(.success), warning: c(.warning), error: c(.error),
            messageRead: c(.messageRead),
            background1: c(.background1), background2: c(.background2), background3: c(.background3),
            background4: c(.background4),
            strokeDefault: c(.strokeDefault), strokeLight: c(.strokeLight), strokeDark: c(.strokeDark),
            strokeHighlight: c(.strokeHighlight),
            textPrimary: c(.textPrimary), textSecondary: c(.textSecondary), textTertiary: c(.textTertiary),
            textDisabled: c(.textDisabled), textWhite: c(.textWhite), textHighlight: c(.textHighlight),
            iconTintPrimary: c(.iconTintPrimary), iconTintSecondary: c(.iconTintSecondary),
            iconTintTertiary: c(.iconTintTertiary), iconTintWhite: c(.iconTintWhite),
            iconTintHighlight: c(.iconTintHighlight),
            primaryButtonBackground: c(.primaryButtonBackground), primaryButtonIconTint: c(.primaryButtonIconTint),
            primaryButtonText: c(.primaryButtonText),
            secondaryButtonBackground: c(.secondaryButtonBackground),
            secondaryButtonIconTint: c(.secondaryButtonIconTint), secondaryButtonText: c(.secondaryButtonText),
            linkButton: c(.linkButton), fabButtonBackground: c(.fabButtonBackground),
            fabButtonIconTint: c(.fabButtonIconTint),
            white: c(.white), black: c(.black))
    }

    /// v5's default scheme: primary #6852D6 in both modes (Theme:12-13).
    public static let light = derived(primary: color(CometChatPalette.defaultPrimary), isDark: false)
    public static let dark  = derived(primary: color(CometChatPalette.defaultPrimary), isDark: true)

    static func color(_ c: CometChatPalette.RGBA) -> Color {
        Color(.sRGB, red: c.red, green: c.green, blue: c.blue, opacity: c.alpha)
    }

    static func rgba(_ color: Color, isDark: Bool) -> CometChatPalette.RGBA {
        let trait = UITraitCollection(userInterfaceStyle: isDark ? .dark : .light)
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        UIColor(color).resolvedColor(with: trait).getRed(&r, green: &g, blue: &b, alpha: &a)
        return CometChatPalette.RGBA(red: Double(r), green: Double(g), blue: Double(b), alpha: Double(a))
    }

    static func resolvesToPrimary(_ token: CometChatPalette.Token) -> Bool {
        switch CometChatPalette.definition(of: token) {
        case .reference(let other): other == .primary || resolvesToPrimary(other)
        default: token == .primary
        }
    }
}

// MARK: - Typography (28 tokens, Android-named)

public struct CometChatTypography: Equatable, Sendable {
    public var titleBold, titleMedium, titleRegular: Font
    public var heading1Bold, heading1Medium, heading1Regular: Font
    public var heading2Bold, heading2Medium, heading2Regular: Font
    public var heading3Bold, heading3Medium, heading3Regular: Font
    public var heading4Bold, heading4Medium, heading4Regular: Font
    public var bodyBold, bodyMedium, bodyRegular: Font
    public var caption1Bold, caption1Medium, caption1Regular: Font
    public var caption2Bold, caption2Medium, caption2Regular: Font
    public var buttonBold, buttonMedium, buttonRegular: Font
    public var linkRegular: Font

    /// The custom family the tokens were built from; nil is the system font.
    public private(set) var family: String?
    /// The Dynamic Type size the tokens were built at.
    public private(set) var dynamicTypeSize: DynamicTypeSize

    /// v5's type scale (appearance spec §2): each token is Core's `CometChatTypeScale` font —
    /// v5's size and weight, scaled on the `.body` curve with no cap (spec §2) — at the default
    /// Dynamic Type size. The environment re-resolves them for the reader's size on every
    /// read (``resolved(for:)``), so tokens still follow Dynamic Type.
    public static func derived(family: String? = nil) -> CometChatTypography {
        derived(family: family, dynamicTypeSize: .large)
    }

    /// The type scale at `dynamicTypeSize`.
    public static func derived(family: String?, dynamicTypeSize: DynamicTypeSize) -> CometChatTypography {
        func f(_ token: CometChatTypeScale.Token) -> Font {
            TypeScaleFontCache.font(token, family: family, size: dynamicTypeSize)
        }
        return CometChatTypography(
            titleBold: f(.titleBold), titleMedium: f(.titleMedium), titleRegular: f(.titleRegular),
            heading1Bold: f(.heading1Bold), heading1Medium: f(.heading1Medium), heading1Regular: f(.heading1Regular),
            heading2Bold: f(.heading2Bold), heading2Medium: f(.heading2Medium), heading2Regular: f(.heading2Regular),
            heading3Bold: f(.heading3Bold), heading3Medium: f(.heading3Medium), heading3Regular: f(.heading3Regular),
            heading4Bold: f(.heading4Bold), heading4Medium: f(.heading4Medium), heading4Regular: f(.heading4Regular),
            bodyBold: f(.bodyBold), bodyMedium: f(.bodyMedium), bodyRegular: f(.bodyRegular),
            caption1Bold: f(.caption1Bold), caption1Medium: f(.caption1Medium), caption1Regular: f(.caption1Regular),
            caption2Bold: f(.caption2Bold), caption2Medium: f(.caption2Medium), caption2Regular: f(.caption2Regular),
            buttonBold: f(.buttonBold), buttonMedium: f(.buttonMedium), buttonRegular: f(.buttonRegular),
            linkRegular: f(.linkRegular),
            family: family, dynamicTypeSize: dynamicTypeSize)
    }
    public static let `default` = derived()

    // Key paths to stored properties are immutable values.
    nonisolated(unsafe) static let paths: [(CometChatTypeScale.Token, WritableKeyPath<CometChatTypography, Font>)] = [
        (.titleBold, \.titleBold), (.titleMedium, \.titleMedium), (.titleRegular, \.titleRegular),
        (.heading1Bold, \.heading1Bold), (.heading1Medium, \.heading1Medium), (.heading1Regular, \.heading1Regular),
        (.heading2Bold, \.heading2Bold), (.heading2Medium, \.heading2Medium), (.heading2Regular, \.heading2Regular),
        (.heading3Bold, \.heading3Bold), (.heading3Medium, \.heading3Medium), (.heading3Regular, \.heading3Regular),
        (.heading4Bold, \.heading4Bold), (.heading4Medium, \.heading4Medium), (.heading4Regular, \.heading4Regular),
        (.bodyBold, \.bodyBold), (.bodyMedium, \.bodyMedium), (.bodyRegular, \.bodyRegular),
        (.caption1Bold, \.caption1Bold), (.caption1Medium, \.caption1Medium), (.caption1Regular, \.caption1Regular),
        (.caption2Bold, \.caption2Bold), (.caption2Medium, \.caption2Medium), (.caption2Regular, \.caption2Regular),
        (.buttonBold, \.buttonBold), (.buttonMedium, \.buttonMedium), (.buttonRegular, \.buttonRegular),
        (.linkRegular, \.linkRegular),
    ]

    /// These tokens at `size`: each token that is still the type scale's is rebuilt at
    /// `size`; a token someone replaced is kept as it is. SwiftUI has no `Font` for a system
    /// font of a given size on the `.default` curve (plan Q3), so the environment's
    /// `cometChatTheme` calls this with its `dynamicTypeSize` on every read.
    public func resolved(for size: DynamicTypeSize) -> CometChatTypography {
        guard size != dynamicTypeSize else { return self }
        var out = self
        for (token, path) in Self.paths
        where self[keyPath: path] == TypeScaleFontCache.font(token, family: family, size: dynamicTypeSize) {
            out[keyPath: path] = TypeScaleFontCache.font(token, family: family, size: size)
        }
        out.dynamicTypeSize = size
        return out
    }
}

/// One `Font` per token, family and Dynamic Type size — so resolving the typography on every
/// environment read costs a lookup, and a token compares equal to itself.
enum TypeScaleFontCache {
    private struct Key: Hashable {
        let token: CometChatTypeScale.Token
        let family: String?
        let size: DynamicTypeSize
    }
    private static let cache = OSAllocatedUnfairLock<[Key: Font]>(initialState: [:])

    static func font(_ token: CometChatTypeScale.Token, family: String?, size: DynamicTypeSize) -> Font {
        let key = Key(token: token, family: family, size: size)
        if let hit = cache.withLock({ $0[key] }) { return hit }
        let traits = UITraitCollection(preferredContentSizeCategory: UIContentSizeCategory(size))
        let font = Font(CometChatTypeScale.scaledFont(token, family: family, traits: traits))
        return cache.withLock { state in
            if let raced = state[key] { return raced }
            state[key] = font
            return font
        }
    }
}

// MARK: - Shapes (5, Android-named) — missing from an earlier draft of the plan

public struct CometChatShapes: Equatable, Sendable {
    public var extraSmall, small, medium, large, extraLarge: CGFloat
    public static let `default` = CometChatShapes(extraSmall: 4, small: 8, medium: 12, large: 16, extraLarge: 28)
}

// MARK: - Theme

public struct CometChatTheme: Equatable, Sendable {
    public var light: CometChatColorScheme
    public var dark: CometChatColorScheme
    public var typography: CometChatTypography
    public var shapes: CometChatShapes
    public var name: String

    public init(light: CometChatColorScheme = .light, dark: CometChatColorScheme = .dark,
                typography: CometChatTypography = .default, shapes: CometChatShapes = .default,
                name: String = "Default") {
        self.light = light; self.dark = dark
        self.typography = typography; self.shapes = shapes; self.name = name
    }

    public func colors(for scheme: ColorScheme) -> CometChatColorScheme {
        scheme == .dark ? dark : light
    }

    /// The axis that earns its keep: a component with a hardcoded colour renders
    /// identically under `.brand` and the default — visible on sight, not by grep.
    public static let brand = CometChatTheme(
        light: .derived(primary: Color(red: 0.95, green: 0.42, blue: 0.15), isDark: false),
        dark:  .derived(primary: Color(red: 1.00, green: 0.55, blue: 0.26), isDark: true),
        name: "Brand")
}

// MARK: - Environment

extension EnvironmentValues {
    /// The theme as set — `cometChatTheme` reads it with its typography resolved for the
    /// environment's `dynamicTypeSize` (appearance plan Q3).
    @Entry var cometChatThemeStorage: CometChatTheme = CometChatTheme()

    /// The theme, its type-scale fonts sized for this environment's Dynamic Type size
    /// (uncapped, spec §2).
    public var cometChatTheme: CometChatTheme {
        get {
            var theme = cometChatThemeStorage
            theme.typography = theme.typography.resolved(for: dynamicTypeSize)
            return theme
        }
        set { cometChatThemeStorage = newValue }
    }
    @Entry public var cometChatRenderPath: RenderPath = .glass
    @Entry public var cometChatConnectionNotice: ConnectionNotice? = nil
}

extension View {
    public func cometChatTheme(_ theme: CometChatTheme) -> some View { environment(\.cometChatTheme, theme) }
    public func cometChatRenderPath(_ path: RenderPath) -> some View { environment(\.cometChatRenderPath, path) }
    public func cometChatConnectionNotice(_ n: ConnectionNotice?) -> some View {
        environment(\.cometChatConnectionNotice, n)
    }
}

import UIKit

/// The Kit's type scale — v5's sizes and weights (appearance spec §2, decision A2), read by
/// both toolkits.
///
/// Every font is built as v5's `CometChatTypography.setFont(size:weight:)` builds it
/// (Typo:63-87): the system font (or a custom family) at the level's size, then
/// `UIFontMetrics.default.scaledFont(for:)` — the `.body` curve for every level. No iOS
/// text-style sizes.
///
/// **No cap** (spec §2): v5 caps at 2× the size (Typo:56, 79-86), and XCUI's accessibility
/// audit reports every capped text as "Dynamic Type font sizes are partially unsupported" —
/// in SwiftUI and UIKit alike, however the font is built. Full Dynamic Type is the platform
/// norm; the base sizes stay v5's.
///
/// A font this returns has been through `UIFontMetrics`: scaling it again throws ("A scaled
/// font returned by UIFontMetrics should not be used to create another scaled font"). Use
/// ``scaledIfNeeded(_:traits:)`` for a font that may or may not be one.
public enum CometChatTypeScale {

    /// A weight of the scale.
    public enum Weight: String, Sendable, CaseIterable {
        case regular, medium, bold

        public var uiFontWeight: UIFont.Weight {
            switch self {
            case .regular: .regular
            case .medium: .medium
            case .bold: .bold
            }
        }
    }

    /// The 28 font tokens — `CometChatTypography`'s properties, by name.
    public enum Token: String, Sendable, CaseIterable {
        case titleBold, titleMedium, titleRegular
        case heading1Bold, heading1Medium, heading1Regular
        case heading2Bold, heading2Medium, heading2Regular
        case heading3Bold, heading3Medium, heading3Regular
        case heading4Bold, heading4Medium, heading4Regular
        case bodyBold, bodyMedium, bodyRegular
        case caption1Bold, caption1Medium, caption1Regular
        case caption2Bold, caption2Medium, caption2Regular
        case buttonBold, buttonMedium, buttonRegular
        case linkRegular

        /// The size at the default Dynamic Type size, in points (Typo:91-276).
        public var size: CGFloat {
            switch self {
            case .titleBold, .titleMedium, .titleRegular: 32
            case .heading1Bold, .heading1Medium, .heading1Regular: 24
            case .heading2Bold, .heading2Medium, .heading2Regular: 20
            case .heading3Bold, .heading3Medium, .heading3Regular: 18
            case .heading4Bold, .heading4Medium, .heading4Regular: 16
            case .bodyBold, .bodyMedium, .bodyRegular: 14
            case .caption1Bold, .caption1Medium, .caption1Regular: 12
            case .caption2Bold, .caption2Medium, .caption2Regular: 10
            case .buttonBold, .buttonMedium, .buttonRegular: 14
            case .linkRegular: 14
            }
        }

        public var weight: Weight {
            switch self {
            case .titleBold, .heading1Bold, .heading2Bold, .heading3Bold, .heading4Bold, .bodyBold,
                 .caption1Bold, .caption2Bold, .buttonBold:
                .bold
            case .titleMedium, .heading1Medium, .heading2Medium, .heading3Medium, .heading4Medium, .bodyMedium,
                 .caption1Medium, .caption2Medium, .buttonMedium:
                .medium
            case .titleRegular, .heading1Regular, .heading2Regular, .heading3Regular, .heading4Regular,
                 .bodyRegular, .caption1Regular, .caption2Regular, .buttonRegular, .linkRegular:
                .regular
            }
        }
    }

    /// The token's font, unscaled: the system font — or `family` — at the token's size and weight.
    public static func baseFont(_ token: Token, family: String? = nil) -> UIFont {
        baseFont(size: token.size, weight: token.weight, family: family)
    }

    public static func baseFont(size: CGFloat, weight: Weight, family: String? = nil) -> UIFont {
        // v5's setFont(name:) path: `UIFont(name:size:)`, then the weight where the family has it.
        if let family, let named = UIFont(name: family, size: size) {
            guard weight != .regular else { return named }
            let d = named.fontDescriptor.addingAttributes(
                [.traits: [UIFontDescriptor.TraitKey.weight: weight.uiFontWeight]])
            return UIFont(descriptor: d, size: size)
        }
        return UIFont.systemFont(ofSize: size, weight: weight.uiFontWeight)
    }

    /// v5's `setFont`: the token's font scaled on the `.body` curve, uncapped. `traits`
    /// nil means "whatever the app is set to now" (the production path, as v5).
    public static func scaledFont(_ token: Token, family: String? = nil,
                                  traits: UITraitCollection? = nil) -> UIFont {
        scaledFont(size: token.size, weight: token.weight, family: family, traits: traits)
    }

    public static func scaledFont(size: CGFloat, weight: Weight, family: String? = nil,
                                  traits: UITraitCollection? = nil) -> UIFont {
        ScaledFonts.shared.insert(
            UIFontMetrics.default.scaledFont(for: baseFont(size: size, weight: weight, family: family),
                                             compatibleWith: traits))
    }

    /// `font` scaled on the `.body` curve unless it already came from here — a theme token,
    /// or a font this function scaled — which is returned as it is. For a style's custom font,
    /// which may be either. (A font scaled by some other `UIFontMetrics` call carries no mark
    /// a public API can read, so it is not recognised.)
    public static func scaledIfNeeded(_ font: UIFont, traits: UITraitCollection? = nil) -> UIFont {
        isScaled(font) ? font : ScaledFonts.shared.insert(UIFontMetrics.default.scaledFont(for: font, compatibleWith: traits))
    }

    /// Whether `font` came from this type scale — through `UIFontMetrics`, so it must not be
    /// scaled again. `UIFont` has no public mark for that (its descriptor is the unscaled
    /// font's), so the scale remembers what it returned, weakly.
    public static func isScaled(_ font: UIFont) -> Bool { ScaledFonts.shared.contains(font) }
}

/// The fonts the scale has returned, held weakly.
private final class ScaledFonts: @unchecked Sendable {
    static let shared = ScaledFonts()
    private let lock = NSLock()
    private let fonts = NSHashTable<UIFont>.weakObjects()

    func insert(_ font: UIFont) -> UIFont {
        lock.withLock { fonts.add(font) }
        return font
    }

    func contains(_ font: UIFont) -> Bool {
        lock.withLock { fonts.contains(font) }
    }
}

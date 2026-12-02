import UIKit
import CometChatCore

/// The call log's style, in UIKit's currency.
///
/// **v5's `CallLogStyle`, name for name** (V5CLS) — so a v5 app's styling code compiles — under
/// the Groups precedent's class name (surface.md §2.5). Each is optional here and falls back to
/// v5's default, resolved from the theme when the screen draws, so a theme change still reaches
/// whatever a style left alone. v5 left the back button, its tint and the separators unapplied;
/// here they are applied, because the back button is the Kit's own item and separators can be
/// switched on (ledger CA21, CA52). The five selection properties stay inert, as in v5: the call
/// log has no selection mode, and they are kept so v5 code compiles.
///
/// After them come the Kotlin View toolkit's properties v5's style lacks, under the Kotlin names.
@objc(CometChatCallLogsStyle)
public class CallLogStyle: NSObject {

    // MARK: v5 — rows
    @objc public var listItemTitleTextColor: UIColor?
    @objc public var listItemTitleFont: UIFont?
    /// The date line's colour. A colour set on the screen's `dateStyle` wins.
    @objc public var listItemSubTitleTextColor: UIColor?
    /// The date line's font. A font set on the screen's `dateStyle` wins.
    @objc public var listItemSubTitleFont: UIFont?
    /// The row's fill. Default `background1`, opaque, as v5's.
    @objc public var listItemBackground: UIColor?
    @objc public var listItemBorderWidth: CGFloat = 0
    @objc public var listItemBorderColor: UIColor?
    @objc public var listItemCornerRadius: CGFloat = 0

    // MARK: v5 — selection, kept for source compatibility (the call log has no selection mode)
    @objc public var listItemSelectedBackground: UIColor?
    @objc public var listItemSelectionImageTint: UIColor?
    @objc public var listItemDeSelectedImageTint: UIColor?
    @objc public var listItemSelectedImage: UIImage?
    @objc public var listItemDeSelectedImage: UIImage?

    // MARK: v5 — container and bar
    @objc public var backgroundColor: UIColor?
    @objc public var borderWidth: CGFloat = 0
    @objc public var borderColor: UIColor?
    @objc public var cornerRadius: CGFloat = 0
    @objc public var titleColor: UIColor?
    @objc public var titleFont: UIFont?
    @objc public var largeTitleColor: UIColor?
    @objc public var largeTitleFont: UIFont?
    /// The navigation bar's fill. v5 paints it in the list's background (V5CLS:62); left unset,
    /// v6 does the same **unless the bar is Liquid Glass**, when the system's material is kept
    /// (the Groups rule). Set it to paint the bar on every path.
    @objc public var navigationBarTintColor: UIColor?
    @objc public var navigationBarItemsTintColor: UIColor?
    @objc public var backIcon: UIImage?
    @objc public var backIconTint: UIColor?

    // MARK: v5 — state views
    @objc public var errorTitleTextFont: UIFont?
    @objc public var errorTitleTextColor: UIColor?
    @objc public var errorSubTitleFont: UIFont?
    @objc public var errorSubTitleTextColor: UIColor?
    @objc public var retryButtonTextColor: UIColor?
    @objc public var retryButtonTextFont: UIFont?
    @objc public var retryButtonBackgroundColor: UIColor?
    @objc public var retryButtonBorderColor: UIColor?
    @objc public var retryButtonBorderWidth: CGFloat = 0
    /// v5's is 0; 8 here, as on the groups list (gaps.md CX10). A negative value means "unset".
    @objc public var retryButtonCornerRadius: CGFloat = -1
    @objc public var emptyTitleTextFont: UIFont?
    @objc public var emptyTitleTextColor: UIColor?
    @objc public var emptySubTitleFont: UIFont?
    @objc public var emptySubTitleTextColor: UIColor?

    // MARK: v5 — separators (hidden unless asked for, ledger CA52)
    /// The row separator's colour.
    @objc public var tableViewSeparator: UIColor?
    /// v5's second name for it; `tableViewSeparator` wins when both are set.
    @objc public var separatorColor: UIColor?

    // MARK: v5 — the row's icons
    @objc public var incomingCallIcon: UIImage?
    @objc public var incomingCallIconTint: UIColor?
    @objc public var outgoingCallIcon: UIImage?
    @objc public var outgoingCallIconTint: UIColor?
    @objc public var missedCallTitleColor: UIColor?
    /// Unset: the host app's `missedCall` asset when it has one, as v5 looked for it, else the
    /// Kit's own (gaps.md CX8).
    @objc public var missedCallIcon: UIImage?
    @objc public var missedCallIconTint: UIColor?
    @objc public var audioCallIcon: UIImage?
    @objc public var audioCallIconTint: UIColor?
    @objc public var videoCallIcon: UIImage?
    @objc public var videoCallIconTint: UIColor?

    // MARK: Kotlin View toolkit — what its style has and v5's lacks
    /// The line under the navigation bar. Unset, the bar keeps the system's own (v5 draws
    /// none of its own; the look is v5's); set, the bar's bottom line takes this colour.
    @objc public var toolbarSeparatorColor: UIColor?
    @objc public var separatorHeight: CGFloat = 1
    /// The shimmer's base. Default `background4`, v5's, with a `background3` band sweeping over it.
    @objc public var shimmerColor: UIColor?

    @objc public override init() { super.init() }

    /// A style with the same values. Every instance of the controller starts from a copy of
    /// `CometChatCallLogs.style`, so changing one screen's style does not change the default.
    @objc public func copied() -> CallLogStyle {
        let copy = CallLogStyle()
        var count: UInt32 = 0
        guard let properties = class_copyPropertyList(CallLogStyle.self, &count) else { return copy }
        defer { free(properties) }
        for i in 0..<Int(count) {
            let name = String(cString: property_getName(properties[i]))
            copy.setValue(value(forKey: name), forKey: name)
        }
        return copy
    }
}

/// v5's `DateStyle` for the call log's date line: a font or colour set here wins over the
/// style's `listItemSubTitleFont` / `listItemSubTitleTextColor` (V5CL's `resolvedDateStyle`).
@objc(CometChatDateStyle)
public class DateStyle: NSObject {
    @objc public var textFont: UIFont?
    @objc public var textColor: UIColor?

    @objc public override init() { super.init() }

    @objc public func copied() -> DateStyle {
        let copy = DateStyle()
        copy.textFont = textFont
        copy.textColor = textColor
        return copy
    }
}

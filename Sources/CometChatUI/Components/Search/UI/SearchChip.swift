import SwiftUI
import CometChatCore

/// One filter chip — v5's `FilterCell`, to the pixel (glass.md SG3, SG4).
///
/// Selected is a **tint, never a restyle**: on the glass path the capsule takes the material and
/// v5's `extendedPrimary100` fill becomes the glass's tint, with v5's 1 pt `extendedPrimary200`
/// border kept. Off the glass path it is v5's opaque fill on both states, byte for byte.
public struct SearchChip: View {

    private let filter: SearchFilter
    private let isSelected: Bool
    private let style: ResolvedSearchChipStyle

    init(filter: SearchFilter, isSelected: Bool, style: ResolvedSearchChipStyle) {
        self.filter = filter
        self.isSelected = isSelected
        self.style = style
    }

    /// v5's 14 pt, SCALED. `Font.system(size:)` is a fixed size, so the only way to make a chip
    /// grow with the text-size setting in SwiftUI is to scale the number.
    ///
    /// Ashfaq, 2026-10-07: "yes they should and both toolkits must have the same behaviour." The
    /// chips were the one control on the screen that ignored Dynamic Type — v5 sets a raw
    /// `systemFont(ofSize: 14)` and then `adjustsFontForContentSizeCategory = true`, a line that
    /// does nothing to an unscaled font and reads as an oversight rather than an intent. The
    /// UIKit chip scales its label and its glyph to match, and `AppearanceParityTests` pins that
    /// the two rails reach the same height at the same content size category.
    @ScaledMetric(relativeTo: .subheadline) private var fontSize = SearchMetrics.chipFontSize

    /// v5's 33 pt, scaled by the SAME metric the UIKit chip uses. Both toolkits take one agreed
    /// number through one agreed scale rather than each measuring its own stack — which is what
    /// made them 5–6 pt apart at the accessibility sizes until the parity suite caught it.
    @ScaledMetric(relativeTo: .subheadline) private var chipHeight = SearchMetrics.chipHeight

    public var body: some View {
        HStack(spacing: SearchMetrics.chipStackSpacing) {
            Image(systemName: CometChatStrings.searchFilterIcon(filter))
                .foregroundStyle(isSelected ? style.selectedIconTint : style.iconTint)
            Text(CometChatStrings.searchFilterTitle(filter))
                .font(.system(size: fontSize))
                .foregroundStyle(isSelected ? style.selectedTextColor : style.textColor)
                // One line still: a chip is a label, not a paragraph. It grows rather than
                // wraps, and the rail wraps to more rows instead.
                .lineLimit(1)
        }
        .padding(.horizontal, SearchMetrics.chipHorizontalInset)
        .frame(minHeight: chipHeight)
        .modifier(SearchChipBackground(isSelected: isSelected, style: style))
        // BOTH shapes, and this is a real defect rather than a nicety. An unselected chip on the
        // glass path has no opaque background view — only the material — so SwiftUI shrinks the
        // combined accessibility element to the LABEL: 71 × 17 instead of the capsule's 97 × 33.
        // The capsule stays hit-testable by coordinate, so nothing looks wrong; what is wrong is
        // that it falls under the 44 pt hit-area minimum and VoiceOver's focus ring hugs the text
        // instead of the pill. Found by `search/spike-chiprail` (spike-report.md §5.6).
        .contentShape(.rect(cornerRadius: SearchMetrics.chipRadius))
        .contentShape(.accessibility, .rect(cornerRadius: SearchMetrics.chipRadius))
        .accessibilityElement(children: .combine)
    }
}

/// The capsule behind the chip. Separated so the `#available` and the two paths live in one place
/// rather than in the chip's body, which is otherwise identical across them.
private struct SearchChipBackground: ViewModifier {
    let isSelected: Bool
    let style: ResolvedSearchChipStyle

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: style.cornerRadius, style: .continuous)

        if style.isMaterial, #available(iOS 26.0, *) {
            // SG3 — each chip is its own glass capsule (plan §7 D10). Chosen knowing glass-on-glass
            // is the risky option, rendered on a device before it was fixed, and explicitly
            // revisitable. `.interactive()` because a chip responds to touch, as the floating
            // actions do and as a bar does not.
            let effect: Glass = isSelected
                ? .regular.tint(style.selectedBackgroundColor).interactive()
                : .regular.interactive()
            content
                .glassEffect(effect, in: shape)
                .overlay(isSelected
                         ? shape.strokeBorder(style.selectedBorderColor, lineWidth: 1) : nil)
        } else {
            content
                .background(shape.fill(isSelected ? style.selectedBackgroundColor
                                                  : style.backgroundColor))
                .overlay(isSelected
                         ? shape.strokeBorder(style.selectedBorderColor, lineWidth: 1) : nil)
                .clipShape(shape)
        }
    }
}

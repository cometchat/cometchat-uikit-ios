import SwiftUI

/// Sparse overrides for the scope sheet. iOS v5's `ScopeChangeStyle`, property for property
/// (cited `V5SCS:`), under the Kit's spellings. Android's sheet has no style of its own.
public struct ScopeChangeStyle: Equatable, Sendable {
    public var backgroundColor: Color?
    public var strokeColor: Color?
    public var strokeWidth: CGFloat?
    public var cornerRadius: CGFloat?
    public var changeIcon: Image?
    public var changeIconTint: Color?
    public var titleColor: Color?
    public var titleFont: Font?
    public var subtitleColor: Color?
    public var subtitleFont: Font?
    public var saveButtonBackgroundColor: Color?
    public var cancelButtonBackgroundColor: Color?
    public var optionContainerStrokeColor: Color?
    public var optionContainerStrokeWidth: CGFloat?
    public var optionContainerCornerRadius: CGFloat?
    public var selectedOptionBackgroundColor: Color?
    public var optionBackgroundColor: Color?
    public var optionTextColor: Color?
    public var selectedOptionTextColor: Color?
    public var optionFont: Font?
    public var selectedOptionIcon: Image?
    public var optionIcon: Image?

    public init() {}
}

package struct ResolvedScopeChangeStyle {
    public let backgroundColor: Color
    public let strokeColor: Color, strokeWidth: CGFloat, cornerRadius: CGFloat
    public let iconDiscColor: Color
    public let changeIcon: Image, changeIconTint: Color
    public let titleColor: Color, titleFont: Font
    public let subtitleColor: Color, subtitleFont: Font
    public let saveButtonBackgroundColor: Color, saveButtonTextColor: Color
    public let cancelButtonBackgroundColor: Color, cancelButtonTextColor: Color, cancelButtonStrokeColor: Color
    public let buttonFont: Font
    public let optionContainerStrokeColor: Color, optionContainerStrokeWidth: CGFloat
    public let optionContainerCornerRadius: CGFloat
    public let selectedOptionBackgroundColor: Color, optionBackgroundColor: Color
    public let optionTextColor: Color, selectedOptionTextColor: Color
    public let optionFont: Font
    public let selectedOptionIcon: Image
    public let optionIcon: Image, optionIconTint: Color

    init(_ s: ScopeChangeStyle, theme: CometChatTheme, colorScheme: ColorScheme) {
        let c = theme.colors(for: colorScheme); let t = theme.typography
        // Opaque on every OS: a sheet's content is not chrome (glass.md GMG8).
        backgroundColor = s.backgroundColor ?? c.background1                          // V5SCS:13
        strokeColor = s.strokeColor ?? .clear                                         // V5SCS:14
        strokeWidth = s.strokeWidth ?? 0                                              // V5SCS:15
        cornerRadius = s.cornerRadius ?? 0
        iconDiscColor = c.background2                                                 // V5SC:38
        changeIcon = s.changeIcon ?? Image(systemName: "arrow.triangle.2.circlepath.circle")  // V5SCS:18
        changeIconTint = s.changeIconTint ?? c.primary                                // V5SCS:19
        titleColor = s.titleColor ?? c.textPrimary                                    // V5SCS:21
        titleFont = s.titleFont ?? t.heading2Medium                                   // V5SCS:22
        subtitleColor = s.subtitleColor ?? c.textSecondary                            // V5SCS:24
        subtitleFont = s.subtitleFont ?? t.bodyRegular                                // V5SCS:25
        saveButtonBackgroundColor = s.saveButtonBackgroundColor ?? c.primary          // V5SCS:27
        saveButtonTextColor = c.primaryButtonText
        cancelButtonBackgroundColor = s.cancelButtonBackgroundColor ?? c.background1  // V5SCS:28
        cancelButtonTextColor = c.error
        cancelButtonStrokeColor = c.strokeDark
        buttonFont = t.buttonMedium
        optionContainerStrokeColor = s.optionContainerStrokeColor ?? c.strokeLight    // V5SCS:31
        optionContainerStrokeWidth = s.optionContainerStrokeWidth ?? 1                // V5SCS:32
        optionContainerCornerRadius = s.optionContainerCornerRadius ?? 8              // V5SCS:33
        selectedOptionBackgroundColor = s.selectedOptionBackgroundColor ?? c.neutral200   // V5SCS:34
        optionBackgroundColor = s.optionBackgroundColor ?? c.background1              // V5SCS:35
        optionTextColor = s.optionTextColor ?? c.textSecondary                        // V5SCS:36
        selectedOptionTextColor = s.selectedOptionTextColor ?? c.textPrimary          // V5SCS:37
        optionFont = s.optionFont ?? t.bodyMedium                                     // V5SCS:38
        selectedOptionIcon = s.selectedOptionIcon ?? Image(.optionSelected)           // V5SCS:40
        optionIcon = s.optionIcon ?? Image(.optionDeselected)                         // V5SCS:41
        optionIconTint = c.strokeDefault
    }
}

import SwiftUI
import CometChatCore

/// Cancel and Report — v5's row (`CometChatFlagMessage.swift:260-282` on master-v5): equal
/// widths, 12 apart, 44 tall. Cancel borderless; Report `primary` with a white label, radius 8,
/// at alpha 0.4 while no reason is selected. While submitting, a spinner replaces Report's label
/// **and the button stays enabled** — a second tap sends a second flag (android-bugs.md B-2).
struct FlagMessageFooter: View {
    let cancelText: String
    let reportText: String
    let isReportEnabled: Bool
    let showProgress: Bool
    let style: ResolvedFlagMessageStyle
    let onCancel: () -> Void
    let onReport: () -> Void

    var body: some View {
        HStack(spacing: M.buttonSpacing) {
            Button(action: onCancel) {
                Text(cancelText)
                    .font(style.cancelButtonTextStyle)
                    .foregroundStyle(style.cancelButtonEnabledTextColor)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(buttonShape.fill(style.cancelButtonEnabledBackgroundColor))
                    .overlay(stroke)
                    .contentShape(buttonShape)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("cometchat.flagMessage.cancel")

            Button(action: { if isReportEnabled { onReport() } }) {
                ZStack {
                    Text(reportText)
                        .font(style.reportButtonTextStyle)
                        .foregroundStyle(isReportEnabled ? style.reportButtonEnabledTextColor
                                                         : style.reportButtonDisabledTextColor)
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                        .opacity(showProgress ? 0 : 1)
                    ProgressView()
                        .progressViewStyle(.circular)
                        .tint(style.progressIndicatorColor)
                        .opacity(showProgress ? 1 : 0)
                        .accessibilityHidden(true)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(buttonShape.fill(isReportEnabled ? style.reportButtonEnabledBackgroundColor
                                                             : style.reportButtonDisabledBackgroundColor))
                .overlay(stroke)
                .contentShape(buttonShape)
                .opacity(isReportEnabled ? 1 : M.disabledAlpha)
            }
            .buttonStyle(.plain)
            .disabled(!isReportEnabled)
            .accessibilityLabel(reportText)
            .accessibilityIdentifier("cometchat.flagMessage.report")
        }
        .frame(height: M.buttonHeight)
    }

    private var buttonShape: RoundedRectangle {
        RoundedRectangle(cornerRadius: style.buttonCornerRadius)
    }

    @ViewBuilder private var stroke: some View {
        if style.buttonStrokeWidth > 0 {
            buttonShape.strokeBorder(style.buttonStrokeColor, lineWidth: style.buttonStrokeWidth)
        }
    }
}

private typealias M = FlagMessageMetrics

import SwiftUI

// The transient error bar — Compose's `CometChatErrorAlert` (`shared/erroralert/`,
// ff3d94b42), in v5's `CometChatErrorState` look (`Attachment Tray/CometChatErrorStateStyle.swift`,
// origin/master-v5): the message and a ✕ on the error colour, two lines at most, gone
// after 4 s or on ✕. The composer shows a rejected attachment's reason with it, 8 pt above
// itself (MC:1932-1968).

/// The error bar's style — Compose's `CometChatErrorAlertStyle`: its 5 properties, its
/// names, its theme defaults. The composer's `attachmentErrorAlertStyle`.
public struct CometChatErrorAlertStyle: Equatable, Sendable {
    public var backgroundColor: Color?
    public var contentColor: Color?
    public var closeIconTint: Color?
    public var cornerRadius: CGFloat?
    public var textStyle: Font?

    public init(backgroundColor: Color? = nil, contentColor: Color? = nil, closeIconTint: Color? = nil,
                cornerRadius: CGFloat? = nil, textStyle: Font? = nil) {
        self.backgroundColor = backgroundColor
        self.contentColor = contentColor
        self.closeIconTint = closeIconTint
        self.cornerRadius = cornerRadius
        self.textStyle = textStyle
    }
}

/// ``CometChatErrorAlertStyle`` resolved — errorColor, white, white, 8, caption1Medium.
package struct ResolvedErrorAlertStyle {
    public let backgroundColor: Color
    public let contentColor: Color
    public let closeIconTint: Color
    public let cornerRadius: CGFloat
    public let textStyle: Font

    public init(_ s: CometChatErrorAlertStyle, theme: CometChatTheme, colorScheme: ColorScheme) {
        let c = theme.colors(for: colorScheme)
        backgroundColor = s.backgroundColor ?? c.error
        contentColor = s.contentColor ?? c.white
        closeIconTint = s.closeIconTint ?? c.white
        cornerRadius = s.cornerRadius ?? 8
        textStyle = s.textStyle ?? theme.typography.caption1Medium
    }
}

/// A short error with a ✕, dismissed after `displayDuration` or on ✕.
///
/// Driven by `message`: `nil` or blank renders nothing. `onDismiss` fires when the timer
/// runs out and when ✕ is tapped; the caller clears the message.
public struct CometChatErrorAlert: View {
    let message: String?
    let style: CometChatErrorAlertStyle
    let displayDuration: TimeInterval
    let onDismiss: () -> Void

    @Environment(\.cometChatTheme) private var theme
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.cometChatToastAnnouncer) private var announce

    /// Compose's 4,000 ms.
    public static let defaultDisplayDuration: TimeInterval = 4

    public init(message: String?, style: CometChatErrorAlertStyle = .init(),
                displayDuration: TimeInterval = CometChatErrorAlert.defaultDisplayDuration,
                onDismiss: @escaping () -> Void) {
        self.message = message; self.style = style
        self.displayDuration = displayDuration; self.onDismiss = onDismiss
    }

    /// Compose's `message.isNullOrBlank()`.
    static func shows(_ message: String?) -> Bool {
        guard let message else { return false }
        return !message.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    public var body: some View {
        if let message, Self.shows(message) {
            let s = ResolvedErrorAlertStyle(style, theme: theme, colorScheme: colorScheme)
            HStack(alignment: .center, spacing: 8) {                                  // v5: p2
                Text(message)
                    .font(s.textStyle)
                    .foregroundStyle(s.contentColor)
                    .lineLimit(2)
                    .truncationMode(.tail)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityIdentifier("cometchat.errorAlert.message")
                Button(action: onDismiss) {
                    Image(systemName: "xmark")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 14, height: 14)
                        .foregroundStyle(s.closeIconTint)
                        .frame(width: 20, height: 20)
                        .frame(minWidth: 44, minHeight: 44)                           // hit area
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .padding(.vertical, -12)
                .accessibilityLabel(CometChatStrings.composerClose)
                .accessibilityIdentifier("cometchat.errorAlert.close")
            }
            .padding(.leading, 12)                                                    // v5: p3
            .padding(.trailing, 0)
            .padding(.vertical, 12)
            .background(RoundedRectangle(cornerRadius: s.cornerRadius).fill(s.backgroundColor))
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("cometchat.errorAlert")
            .task(id: message) {
                announce(message)
                try? await Task.sleep(for: .seconds(displayDuration))
                guard !Task.isCancelled else { return }
                onDismiss()
            }
        }
    }
}

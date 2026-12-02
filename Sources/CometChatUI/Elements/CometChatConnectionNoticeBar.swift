import SwiftUI

// MARK: - Connection notice (states 15 & 17 — an overlay, not a data state)

public struct CometChatConnectionNoticeBar: View {
    @Environment(\.cometChatTheme) private var theme
    @Environment(\.colorScheme) private var colorScheme
    private let notice: ConnectionNotice
    public init(notice: ConnectionNotice) { self.notice = notice }

    public var body: some View {
        let c = theme.colors(for: colorScheme)
        HStack(spacing: 8) {
            if notice == .reconnecting { ProgressView().controlSize(.small) }
            else { Image(systemName: icon).font(.caption) }
            Text(label).font(theme.typography.caption2Medium)
            Spacer(minLength: 0)
        }
        .foregroundStyle(c.textSecondary)
        .padding(.horizontal, 16).padding(.vertical, 6)
        .frame(maxWidth: .infinity)
        .background(background(c))
        .accessibilityElement(children: .combine)
        .accessibilityLabel(label)
    }
    private var icon: String {
        notice == .throttled ? "hourglass" : "wifi.slash"
    }
    private var label: String {
        switch notice {
        case .reconnecting: return CometChatStrings.reconnecting
        case .throttled:    return CometChatStrings.throttled
        case .offline:      return CometChatStrings.offline
        }
    }
    private func background(_ c: CometChatColorScheme) -> Color {
        notice == .throttled ? c.warning.opacity(0.16) : c.background3
    }
}

// MARK: - Previews

#Preview("Connection notice — every state") {
    VStack(spacing: 0) {
        ForEach(ConnectionNotice.allCases, id: \.self) { CometChatConnectionNoticeBar(notice: $0) }
    }
}

#Preview("Connection notice — dark") {
    VStack(spacing: 0) {
        ForEach(ConnectionNotice.allCases, id: \.self) { CometChatConnectionNoticeBar(notice: $0) }
    }.environment(\.colorScheme, .dark)
}

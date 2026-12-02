import SwiftUI

// MARK: - Message-type glyph

public struct MessageTypeGlyph: View {
    private let type: MessageTypeIcon
    private let tint: Color
    public init(type: MessageTypeIcon, tint: Color) { self.type = type; self.tint = tint }
    public var body: some View {
        Image(systemName: symbol)
            .font(.system(size: 14, weight: .regular))   // Android: 14.dp
            .foregroundStyle(tint)
            .accessibilityHidden(true)
    }
    /// From Core, so the UIKit cell draws the same glyph (`MessageTypeIcon.symbolName`).
    private var symbol: String { type.symbolName }
}

// MARK: - Previews

#Preview("Message-type glyphs") {
    HStack(spacing: 14) {
        ForEach(MessageTypeIcon.allCases, id: \.self) { MessageTypeGlyph(type: $0, tint: .secondary) }
    }.padding()
}

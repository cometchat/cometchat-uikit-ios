import SwiftUI
import CometChatCore

// The sticker bubble (bubbles.md §4.10). Behaviour is Compose's `CometChatStickerBubble`
// (`CometChatStickerBubble.kt:118-179`, drawn from `InternalContentRenderer.kt:1503-1518`): the
// image from `customData.sticker_url`, aspect-fit, a spinner while it loads, a failed box when it
// cannot, announced by its name. Its chrome — no container, the time in a pill — is the row's,
// decided by Core's `StickerMessage.drawsStickerChrome` after every style tier, as Compose decides
// it by category and type (`CometChatMessageBubble.kt:420-456`; L160). The look is v5's
// (`StickersExtensionDecorator.swift:119-127`, `CometChatStickerBubble.swift:10-69`):
//
//   content     160 × 160; margins p1 top / leading / trailing, p2 bottom        SED:126, CSB:57-62
//   ├─ loaded   the image, aspect-fit                                            SED:125
//   ├─ loading  a medium spinner over neutral100                                 CSB:19-25
//   └─ failed   Compose's box: background3, Caption1 regular textTertiary text   CSB.kt:163-175
//               (v5 has no failed state — its spinner never stops)
//   chrome      container clear; time, receipt and indicators in a black 60 % pill, white,
//               corner r2 — both plain again when the sticker quotes a message   MessageUtils:67-90
//
// Not taken from Compose: its 240 × 196 box, its 32 dp `iconTintSecondary` spinner and its
// backgroundColor2 60 % chip with a `textColorSecondary` time (`InternalContentRenderer.kt:1858-1866`).
// Compose's image loader registers no GIF decoder, so an animated sticker shows its first frame (L164).
// Not taken: an animated sticker plays, as the UIKit toolkit's and v5's do — through the source's
// frames when it has them (`AnimatedImageSource`, ENG-57503); with any other source, the still.
// No style of its own: Compose's `CometChatStickerBubbleStyle` holds only the container fields,
// which are the `MessageBubbleStyle` around it (B4).

/// The built-in sticker factory — `custom/extension_sticker`.
public struct StickerBubbleFactory: BubbleFactory {
    public init() {}
    public var kind: MessageKind { .sticker }

    @MainActor public func content(_ message: ChatMessage, _ alignment: MessageAlignment) -> AnyView {
        AnyView(StickerBubbleContent(message: message))
    }
}

/// v5's sticker measurements (v6 has no spacing tokens — bubbles.md §3).
enum StickerBubbleMetrics {
    /// v5 pins the sticker bubble to 160 × 160 (`StickersExtensionDecorator.swift:126`).
    static let side: CGFloat = 160
    /// The stack's margins: p1 top, leading and trailing, p2 bottom (`CometChatStickerBubble.swift:57-62`).
    static let margins = EdgeInsets(top: 4, leading: 4, bottom: 8, trailing: 4)
}

/// The sticker: Compose's content, v5's frame.
struct StickerBubbleContent: View {
    let message: ChatMessage

    @Environment(\.cometChatTheme) private var theme
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.cometChatImageSource) private var source
    /// The sticker's frames once loaded, when it animates.
    @State private var animated: UIImage?

    var body: some View {
        let c = theme.colors(for: colorScheme)
        let url = StickerMessage.url(message.custom)
        // The still sticker and its states, as the keyboard draws them; a sticker that animates
        // plays in its place, laid out as the still is.
        StickerImage(url: url, spinnerSize: .regular,
                     loadingBackground: c.neutral100) {
            // Compose's error slot (`CometChatStickerBubble.kt:163-175`); its text is the mapper's (L162).
            ZStack {
                c.background3
                if let failed = message.strings.stickerLoadFailed {
                    Text(failed)
                        .font(theme.typography.caption1Regular)
                        .foregroundStyle(c.textTertiary)
                        .multilineTextAlignment(.center)
                        .accessibilityIdentifier("cometchat.message.sticker.failed")
                }
            }
        }
        .opacity(animated == nil ? 1 : 0)
        .overlay {
            if let animated {
                LoadedImageView(LoadedImage(animated), contentMode: .fit)
            }
        }
        .task(id: url) {
            animated = await Self.animatedFrames(url, from: source)
        }
        .padding(StickerBubbleMetrics.margins)
        .frame(width: StickerBubbleMetrics.side, height: StickerBubbleMetrics.side)
        // One element named as Compose names it: the sticker's name, else "Sticker" (L161).
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(StickerMessage.accessibilityLabel(message.custom))
        .accessibilityAddTraits(.isImage)
        .accessibilityIdentifier("cometchat.message.sticker")
    }
}

extension StickerBubbleContent {
    /// The sticker with its frames, when `source` has them and it animates; else `nil`, and the
    /// still draws.
    static func animatedFrames(_ url: String, from source: any ImageSource) async -> UIImage? {
        guard let animating = source as? any AnimatedImageSource,
              let loadable = StickerImage<EmptyView>.loadableURL(url),
              let image = await animating.animatableImage(for: loadable) else { return nil }
        return LoadedImage(image).animated
    }
}

extension ResolvedMessageBubbleStyle {
    /// v5's sticker chrome over the resolved container (`StickerBubbleStyle.swift:32-59`,
    /// `MessageUtils.swift:79-89`): no fill, and the time white in a black 60 % pill with corner
    /// `r2`. Everything else — corner, border, fonts, the nested content styles — stays the tiers'.
    func stickerChrome(theme: CometChatTheme, colorScheme: ColorScheme) -> ResolvedMessageBubbleStyle {
        let c = theme.colors(for: colorScheme)
        var chrome = ResolvedMessageBubbleStyle.merging(
            MessageBubbleStyle(backgroundColor: .clear, timeTextColor: c.white), over: self)
        chrome.timePillBackground = CometChatColorScheme.color(
            CometChatPalette.color(.bubbleStickerTimePill, colorScheme == .dark ? .dark : .light))
        chrome.timePillCornerRadius = theme.shapes.small     // r2
        return chrome
    }
}

// MARK: - Previews

#Preview("Sticker — loaded, loading, failed") {
    let sticker = { (id: MessageID, url: String) in
        ChatMessage(id: id, kind: .sticker, conversationID: "c", sender: ChatMessage.sampleAlice,
                    sentAt: ChatMessage.sampleNow,
                    custom: CustomPayload(customType: "extension_sticker",
                                          data: ["sticker_url": .string(url), "sticker_name": .string("wave")]),
                    strings: MessageText(stickerLoadFailed: StickerMessage.composeLoadFailed))
    }
    HStack {
        StickerBubbleContent(message: sticker(1, "poc://sticker/wave.png"))
        StickerBubbleContent(message: sticker(2, ""))
    }
    .padding()
}

import SwiftUI

// The viewers' chrome, in v5's look (imageviewer.md §6; V5M = v5
// `CometChatMediaViewer.swift`): the bar and the no-preview page. v5's alphas are the
// palette's `mediaViewer…` constants (appearance spec §1.3); its literal font sizes are
// scaled on the spec §2 curve — `UIFontMetrics.default`, uncapped.

/// A spec §1.3 constant, as a SwiftUI colour. The viewers' are the same in both modes.
func mediaViewerConstant(_ k: CometChatPalette.Constant, _ colorScheme: ColorScheme) -> Color {
    CometChatColorScheme.color(CometChatPalette.color(k, colorScheme == .dark ? .dark : .light))
}

/// A v5 literal font — "18 semibold", "12 medium" — scaled on the spec §2 curve,
/// `UIFontMetrics.default`, uncapped, for `dynamicTypeSize`.
func mediaViewerFont(_ size: CGFloat, _ weight: UIFont.Weight, _ dynamicTypeSize: DynamicTypeSize) -> UIFont {
    let traits = UITraitCollection(preferredContentSizeCategory: UIContentSizeCategory(dynamicTypeSize))
    return UIFontMetrics.default.scaledFont(for: .systemFont(ofSize: size, weight: weight), compatibleWith: traits)
}

/// The bar: an opaque strip from the top edge through a 44 pt bar below the safe area —
/// Liquid Glass where `GlassRendering` says so — a white 15 % hairline under it; ✕ at leading 16, download then share at trailing 16,
/// spacing 12 — Android's order (CTO:62-83), v5's metrics (V5M:109-173).
struct MediaViewerBar: View {
    let style: ResolvedImageViewerStyle
    let onBack: () -> Void
    let onDownload: () -> Void
    let onShare: () -> Void

    static let height: CGFloat = 44
    @Environment(\.displayScale) private var displayScale
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        HStack(spacing: 12) {
            Button(action: onBack) {
                Image(systemName: "xmark")
                    .font(.system(size: 17, weight: .semibold))
                    .frame(width: 32, height: 32)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel(CometChatStrings.backAccessibility)
            .accessibilityIdentifier("imageViewer.back")

            Spacer(minLength: 0)

            Button(action: onDownload) {
                style.downloadIcon.renderingMode(.template).resizable().scaledToFit()
                    .frame(width: 20, height: 20)
                    .frame(width: 28, height: 28)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel(CometChatStrings.downloadAccessibility)
            .accessibilityIdentifier("imageViewer.download")

            Button(action: onShare) {
                style.shareIcon.renderingMode(.template)
                    .font(.system(size: 17, weight: .regular))
                    .frame(width: 32, height: 32)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel(CometChatStrings.shareAccessibility)
            .accessibilityIdentifier("imageViewer.share")
            .cometChatShareSource(CometChatShareSource.mediaViewer)
        }
        .buttonStyle(.plain)
        .foregroundStyle(style.iconTintColor)
        .padding(.horizontal, 16)
        .frame(height: Self.height)
        .frame(maxWidth: .infinity)
        .background(alignment: .bottom) {
            ZStack(alignment: .bottom) {
                strip.ignoresSafeArea(edges: .top)
                Rectangle().fill(mediaViewerConstant(.mediaViewerSeparator, colorScheme))  // V5M:125
                    .frame(height: 1 / max(displayScale, 1))
            }
        }
    }

    /// Glass only where `GlassRendering` says so (the resolved style's `toolbarIsMaterial`);
    /// everywhere else — the fallback path, Reduce Transparency, iOS 18–25 — v5's opaque
    /// strip (V5M:113), never a frosted material v5 did not have. The glass is untinted, so
    /// it takes the scheme in force: the presentations force dark (ENG-57717), so it is dark
    /// glass over the black page in a light app too.
    @ViewBuilder private var strip: some View {
        if style.toolbarIsMaterial, #available(iOS 26.0, *) {
            Rectangle().fill(Color.clear).glassEffect(.regular, in: .rect(cornerRadius: 0))
        } else {
            Rectangle().fill(style.toolbarBackgroundColor)
        }
    }
}

/// "No preview available" — v5's page (V5M:412-485): a 96 pt circle in white 12 % with
/// v5's `unsupported` glyph (`cc-unsupported`) at 40 pt, the title, the subtitle and a Download button in the theme's
/// primary colour. Android's translucent card (CNP:51-58) is not drawn; the button's
/// colour is a theme token, not the style (CNP:57-109).
struct NoPreviewPage: View {
    let onDownload: () -> Void

    @Environment(\.cometChatTheme) private var theme
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// v5's glyph box (V5M:455-456).
    static let glyphSize: CGFloat = 40
    /// v5's title, 18 semibold (V5M:426); subtitle, 15 (V5M:433); button, 16 semibold (V5M:481).
    static func titleFont(_ d: DynamicTypeSize) -> UIFont { mediaViewerFont(18, .semibold, d) }
    static func subtitleFont(_ d: DynamicTypeSize) -> UIFont { mediaViewerFont(15, .regular, d) }
    static func buttonFont(_ d: DynamicTypeSize) -> UIFont { mediaViewerFont(16, .semibold, d) }

    /// The Download button's colour — `primaryButtonBackground` of the scheme in force.
    /// The SwiftUI presentation forces the dark scheme (L62, ENG-57717), so this is dark's.
    static func buttonColor(theme: CometChatTheme, colorScheme: ColorScheme) -> Color {
        theme.colors(for: colorScheme).primaryButtonBackground
    }

    var body: some View {
        VStack(spacing: 0) {
            Circle()
                .fill(mediaViewerConstant(.mediaViewerNoPreviewCircle, colorScheme))   // V5M:415
                .frame(width: 96, height: 96)
                .overlay {
                    // v5's `unsupported`, original colours, aspect-fit in 40 × 40 (V5M:418-421, 455-456).
                    Image(CometChatAsset.unsupported)
                        .resizable()
                        .scaledToFit()
                        .frame(width: Self.glyphSize, height: Self.glyphSize)
                }
                .accessibilityHidden(true)
            Spacer().frame(height: 20)
            Text(CometChatStrings.noPreviewAvailable)
                .font(Font(Self.titleFont(dynamicTypeSize)))
                .foregroundStyle(Color.white)
                .multilineTextAlignment(.center)
            Spacer().frame(height: 12)
            Text(CometChatStrings.noPreviewSubtitle)
                .font(Font(Self.subtitleFont(dynamicTypeSize)))
                .foregroundStyle(mediaViewerConstant(.mediaViewerNoPreviewSubtitle, colorScheme))
                .multilineTextAlignment(.center)
            Spacer().frame(height: 24)
            downloadButton
        }
        .padding(.horizontal, 32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    /// One element labelled by its text, with **no button trait** — Compose's
    /// `clickable` has no role (CNP:89-95; imageviewer.md §7).
    private var downloadButton: some View {
        HStack(spacing: 6) {
            Image(systemName: "arrow.down.to.line").font(.system(size: 14, weight: .semibold))
            Text(CometChatStrings.download).font(Font(Self.buttonFont(dynamicTypeSize)))
        }
        .foregroundStyle(Color.white)
        .padding(.horizontal, 24)
        .frame(minWidth: 220, minHeight: 48)
        .background(RoundedRectangle(cornerRadius: 12)
            .fill(Self.buttonColor(theme: theme, colorScheme: colorScheme)))
        .contentShape(Rectangle())
        .onTapGesture(perform: onDownload)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(CometChatStrings.download)
        .accessibilityAction(.default, onDownload)
        // A default action makes SwiftUI add `.isButton`, which Compose's roleless `clickable`
        // does not have: removed, so VoiceOver reads the text alone as it does on Android.
        // Pinned by `MediaViewerAccessibilitySweepTests.testTheNoPreviewDownloadHasNoButtonTrait`.
        .accessibilityRemoveTraits(.isButton)
        .accessibilityIdentifier("imageViewer.noPreview.download")
    }
}

/// v5's large white spinner, centred (V5M:378-384).
struct MediaViewerSpinner: View {
    let color: Color
    var body: some View {
        ProgressView().controlSize(.large).tint(color)
            .accessibilityIdentifier("imageViewer.spinner")
    }
}

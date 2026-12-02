import SwiftUI

/// The single chokepoint where glass is applied, so `#available` exists in
/// exactly one place and the fallback is reachable by passing a value rather
/// than by downgrading the OS.
public struct CometChatGlassChrome: ViewModifier {
    @Environment(\.cometChatRenderPath) private var renderPath
    @Environment(\.cometChatTheme) private var theme
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    /// The opaque colour, when a component's style overrides `background1`.
    var opaqueColor: Color?

    public func body(content: Content) -> some View {
        // Reduce Transparency collapses onto the same opaque treatment as the
        // pre-26 fallback. That overlap is why back-deployment is affordable —
        // we owe the opaque design regardless (master §7.3).
        //
        // iOS 18–25 used to get `.ultraThinMaterial` here, a frosted look v5 never
        // had and no design signed off, contradicting the comment above. It is
        // opaque now; `GlassRendering` holds the rule so the UIKit toolkit and the
        // styles' `chromeBackgroundIsMaterial` cannot disagree with this view.
        let material = GlassRendering.isMaterial(renderPath: renderPath,
                                                 reduceTransparency: reduceTransparency)
        let opaque = opaqueColor ?? theme.colors(for: colorScheme).background1

        Group {
            if material, #available(iOS 26.0, *) {
                content.glassEffect(.regular, in: .rect(cornerRadius: 0))
            } else {
                content.background(opaque)
            }
        }
    }
}

extension View {
    /// Apply to navigation-layer surfaces only. Never to bubbles or list rows.
    ///
    /// - Parameter opaqueColor: what the opaque path paints, when a component's
    ///   style overrides the theme's `background1`. The glass path ignores it —
    ///   the material owns the background there.
    public func cometChatGlassChrome(opaqueColor: Color? = nil) -> some View {
        modifier(CometChatGlassChrome(opaqueColor: opaqueColor))
    }
}

// MARK: - Previews

#Preview("Glass chrome — glass over every backdrop") {
    ScrollView {
        VStack(spacing: 12) {
            ForEach(Backdrop.allCases, id: \.self) { b in
                ZStack(alignment: .top) {
                    Rectangle().fill(.gray).frame(height: 90)
                    Text(b.rawValue).padding().frame(maxWidth: .infinity).cometChatGlassChrome()
                }
                .frame(height: 90).clipped()
            }
        }.padding()
    }
    .cometChatRenderPath(.glass)
}

#Preview("Glass chrome — fallback (opaque)") {
    VStack(spacing: 12) {
        Text("Navigation").padding().frame(maxWidth: .infinity).cometChatGlassChrome()
    }
    .cometChatRenderPath(.fallback)
}

// MARK: - Glass circle (floating actions)

/// A circular glass surface for floating controls. Separate from
/// `cometChatGlassChrome()` because a floating button is `.interactive()` —
/// it responds to touch — where a bar is not.
public struct CometChatGlassCircle: ViewModifier {
    @Environment(\.cometChatRenderPath) private var renderPath
    @Environment(\.cometChatTheme) private var theme
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    public func body(content: Content) -> some View {
        // One gate, the same one `CometChatGlassChrome` above uses. It replaces
        // `renderPath == .fallback || reduceTransparency`, which left iOS 18–25 on the glass
        // path taking a third branch of `.ultraThinMaterial` — the frosted look this file's
        // own comment (`:19-22`) records as removed, for being a look v5 never had and no
        // design signed off. There are two treatments here, not three.
        let material = GlassRendering.isMaterial(renderPath: renderPath,
                                                 reduceTransparency: reduceTransparency)
        let c = theme.colors(for: colorScheme)
        Group {
            if material, #available(iOS 26.0, *) {
                content.glassEffect(.regular.interactive(), in: .circle)
            } else {
                content
                    .background(Circle().fill(c.background2))
                    .overlay(Circle().stroke(c.strokeLight, lineWidth: 1))
                    .shadow(color: .black.opacity(0.16), radius: 10, y: 4)
            }
        }
    }
}

extension View {
    public func cometChatGlassCircle() -> some View { modifier(CometChatGlassCircle()) }
}

// MARK: - Glass capsule (Search's field)

/// The capsule Search's own field wears (`SearchTextField`): interactive glass
/// on iOS 26, the system search field's own fill otherwise — the field the UIKit toolkit's
/// `UISearchController` draws in the same place, so the two toolkits match on either path.
struct CometChatGlassCapsule: ViewModifier {
    @Environment(\.cometChatRenderPath) private var renderPath
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    func body(content: Content) -> some View {
        let material = GlassRendering.isMaterial(renderPath: renderPath,
                                                 reduceTransparency: reduceTransparency)
        Group {
            if material, #available(iOS 26.0, *) {
                content.glassEffect(.regular.interactive(), in: .capsule)
            } else {
                content.background(Color(uiColor: .tertiarySystemFill), in: Capsule())
            }
        }
    }
}

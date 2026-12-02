import SwiftUI

/// A flat seek bar in v5's audio-slider look — the composer tile's audio card (TILE:150-160,
/// 600-602) and the message list's audio cards (`CometChatMultiAttachmentBubbles.swift:1296-1331`,
/// `:1357-1366`): a track, the played part filled, a knob with a hairline edge at the playhead.
/// Shared by both (message-list/bubble-audio moved it here from the composer tile).
///
/// A tap seeks while `enabled`. With `seeksOnDrag`, a horizontal drag seeks as it moves too —
/// Compose's `FlatSeekBar` (`CometChatAudiosBubble.kt:457-512`) — without taking a vertical
/// scroll from the list around it (``HorizontalSeekGesture``, ENG-57998).
struct AudioSeekBar: View {
    let fraction: Double
    let trackColor: Color
    let fillColor: Color
    let knobColor: Color
    let knobStrokeColor: Color
    var trackHeight: CGFloat = AudioSeekBarMetrics.trackHeight
    var knobSize: CGFloat = AudioSeekBarMetrics.knobSize
    /// The bar's own height; the knob's by default.
    var height: CGFloat? = nil
    let enabled: Bool
    var seeksOnDrag = false
    let onSeek: (Double) -> Void

    var body: some View {
        GeometryReader { geo in
            let width = geo.size.width
            let f = min(max(fraction, 0), 1)
            ZStack(alignment: .leading) {
                Capsule().fill(trackColor).frame(height: trackHeight)
                if f > 0 {
                    Capsule().fill(fillColor).frame(width: width * f, height: trackHeight)
                }
                Circle().fill(knobColor)
                    .overlay(Circle().strokeBorder(knobStrokeColor, lineWidth: AudioSeekBarMetrics.knobStrokeWidth))
                    .frame(width: knobSize, height: knobSize)
                    .padding(.leading, max(width - knobSize, 0) * f)
            }
            .frame(width: width, height: geo.size.height)
            .contentShape(Rectangle())
            .onTapGesture(coordinateSpace: .local) { location in
                // `offset.x / size.width` — the bar draws from the leading edge, but a touch's x is
                // physical, so in right-to-left a tap maps from the far edge (composer android-bugs #100).
                if enabled { onSeek(AudioSeekBarMetrics.fraction(x: location.x, width: width)) }
            }
            .gesture(Self.seekGesture(width: width, enabled: enabled, seeksOnDrag: seeksOnDrag, onSeek: onSeek))
        }
        .frame(height: height ?? knobSize)
    }

    /// The bar's drag: across only, and only while `enabled` with `seeksOnDrag` — a drag down that
    /// starts on the bar is the list's scroll (ENG-57998). It seeks as it moves.
    static func seekGesture(width: CGFloat, enabled: Bool, seeksOnDrag: Bool,
                            onSeek: @escaping (Double) -> Void) -> HorizontalSeekGesture {
        HorizontalSeekGesture(seekable: enabled && seeksOnDrag,
                              onChanged: { x in onSeek(AudioSeekBarMetrics.fraction(x: x, width: width)) })
    }
}

/// The seek bar's measurements and mapping.
enum AudioSeekBarMetrics {
    /// v5's slider thumb (`CometChatMultiAttachmentBubbles.swift:1359`; TILE:600-602).
    static let knobSize: CGFloat = 12
    /// v5's thumb edge (`:1364`).
    static let knobStrokeWidth: CGFloat = 0.5
    /// `UISlider`'s track.
    static let trackHeight: CGFloat = 4

    /// Compose's mapping: the touch's x over the bar's width, clamped — whatever the layout
    /// direction (composer android-bugs #100).
    static func fraction(x: CGFloat, width: CGFloat) -> Double {
        guard width > 0 else { return 0 }
        return min(max(Double(x / width), 0), 1)
    }
}

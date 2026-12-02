import Foundation

/// How v5's recorder waveform turns a recorded level into a bar (`AudioWaveformView.swift`,
/// origin/master-v5 — appearance spec 13.9): each level is "amplified for better visual
/// response" before it is drawn, and a bar spans `min + level × (max − min)`. Silence
/// therefore still draws an even row of 15 %-amplified bars, not dots.
///
/// Appearance only: the levels the recorder stores stay Android's (`processAmplitude`);
/// both toolkits' waveforms map them through this when they draw.
package enum CometChatWaveformLevels {

    /// `amplifyAmplitude` (WAV:283-295): below 0.1 → `0.15 + 2a`; below 0.4 →
    /// `0.35 + 1.17 (a − 0.1)`; else `0.7 + 0.5 (a − 0.4)`; clamped to 0.15…1.
    package static func display(_ amplitude: Float) -> Float {
        let a = amplitude
        let v: Float
        if a < 0.1 {
            v = 0.15 + a * 2.0
        } else if a < 0.4 {
            v = 0.35 + (a - 0.1) * 1.17
        } else {
            v = 0.7 + (a - 0.4) * 0.5
        }
        return min(max(v, 0.15), 1)
    }

    /// A bar's height for an already-amplified level (WAV:170-176): `min + level × (max − min)`.
    package static func barHeight(level: Float, minHeight: Double, maxHeight: Double) -> Double {
        minHeight + Double(min(max(level, 0), 1)) * (maxHeight - minHeight)
    }

    /// `getDisplayAmplitudes` (WAV:215-247): while recording, the newest levels that fit
    /// (the bars grow from the leading edge); otherwise every level, evenly sampled down to
    /// `count` when there are more.
    package static func displayed(_ levels: [Float], count: Int, recording: Bool) -> [Float] {
        guard count > 0, !levels.isEmpty else { return [] }
        if levels.count <= count { return levels }
        if recording { return Array(levels.suffix(count)) }
        let step = Float(levels.count) / Float(count)
        return (0..<count).compactMap { i in
            let index = Int(Float(i) * step)
            return index < levels.count ? levels[index] : nil
        }
    }

    /// Whether bar `index` of `count` is drawn in the played colour (WAV:181-190): every bar
    /// while recording; in playback, those with `index / (count − 1) ≤ progress`.
    package static func isActive(index: Int, count: Int, progress: Float, recording: Bool) -> Bool {
        if recording { return true }
        return Float(index) / Float(max(1, count - 1)) <= progress
    }
}

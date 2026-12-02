import Foundation
import AudioToolbox

/// Incoming-message sound. Android parity: `disableSoundForMessages`,
/// `customSoundForMessages`, and the ViewModel's `playSoundEvent`.
///
/// `AudioServices` rather than `AVAudioPlayer`: this is a short UI tick, and
/// `AVAudioPlayer` would need an `AVAudioSession` category — which is the app's
/// decision, not a Kit's. A UI Kit that silently reconfigures the audio session
/// can duck a customer's music or interrupt a call.
public final class CometChatSoundManager: @unchecked Sendable {

    public static let shared = CometChatSoundManager()

    private var cache: [URL: SystemSoundID] = [:]
    private let lock = NSLock()

    public init() {}

    /// - Parameter custom: a bundled sound file. `nil` plays the system tick.
    public func playIncomingMessage(custom: URL? = nil) {
        guard let url = custom else {
            AudioServicesPlaySystemSound(1003)   // system "received message"
            return
        }
        lock.lock()
        let id: SystemSoundID
        if let cached = cache[url] {
            id = cached
        } else {
            var newID: SystemSoundID = 0
            AudioServicesCreateSystemSoundID(url as CFURL, &newID)
            cache[url] = newID
            id = newID
        }
        lock.unlock()
        AudioServicesPlaySystemSound(id)
    }
}

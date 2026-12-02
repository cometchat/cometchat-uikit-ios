import Foundation
import CometChatCore

#if DEBUG
/// The Kit's log events on the device console, for debugging the apps.
public struct ConsoleLogSink: CometChatLogSink {
    public init() {}

    public func receive(_ event: CometChatLogEvent) {
        let fields = event.fields.sorted { $0.key < $1.key }.map { "\($0.key)=\($0.value)" }.joined(separator: " ")
        NSLog("[kit] %@ %@ %@", "\(event.category)", event.message, fields)
        DebugLogFile.append("[kit] \(event.category) \(event.message) \(fields)")
    }
}

/// The console only lasts while a Mac is attached; this file outlives a killed app, a locked
/// phone and a launch by a VoIP push. `Library/Caches/debug.log`, read with
/// `xcrun devicectl device copy from --domain-type appDataContainer`.
public enum DebugLogFile {
    public static func append(_ line: String) {
        guard let dir = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first else { return }
        var now = timeval()
        gettimeofday(&now, nil)
        var seconds = now.tv_sec
        var parts = tm()
        localtime_r(&seconds, &parts)
        let text = String(format: "%02d:%02d:%02d.%03d %@\n", parts.tm_hour, parts.tm_min, parts.tm_sec,
                          Int32(now.tv_usec / 1000), line)
        let fd = open(dir.appendingPathComponent("debug.log").path, O_WRONLY | O_APPEND | O_CREAT, 0o644)
        guard fd >= 0 else { return }
        text.withCString { _ = write(fd, $0, strlen($0)) }
        close(fd)
    }
}
#endif

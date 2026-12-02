import Foundation
import os

// MARK: - The seam

/// Where the Kit reports what it is doing, so a support ticket is answerable.
///
/// Plan gate **BP-8**. Before this existed, "conversations stopped updating for
/// one customer" had no evidence behind it: the Kit did its work silently and
/// the only artefact was a screenshot. Every finding in the trap catalogue that
/// took hours to place — a listener registry silently replacing a registration,
/// a page that fetched forever, a store that failed with no session — is
/// something one line of structured output would have answered immediately.
///
/// ## Plugging in your own
///
/// ```swift
/// struct DatadogSink: CometChatLogSink {
///     func receive(_ event: CometChatLogEvent) {
///         Datadog.log(event.message, level: "\(event.level)", attributes: event.fields)
///     }
/// }
/// CometChatLog.sink = DatadogSink()
/// ```
///
/// ## What it will never contain
///
/// **No message text, no display names, no avatars, no auth tokens, no app
/// credentials.** Diagnosis needs shape, not content: how many conversations,
/// which page, which error code, whether a listener registered. A telemetry seam
/// that ships user content is a data-protection incident wearing a support tool's
/// clothes, and once integrators pipe this to a third-party sink it is their
/// incident too.
///
/// Identifiers are the one judgement call. A conversation id is needed to
/// correlate a report with a session, so ``CometChatLogEvent/Field`` carries it
/// as ``CometChatLogEvent/Field/id(_:)`` — hashed, not raw — which correlates
/// within a session without being a stable handle on a person.
public enum CometChatLog {

    /// The sink events are delivered to. `nil` means the Kit stays silent, which
    /// is the default: an SDK that logs uninvited is noise in someone else's app.
    ///
    /// Set once during setup. Reads and writes are serialised, so this is safe
    /// from any thread, but changing it mid-flight is a smell rather than a
    /// supported pattern.
    public static var sink: (any CometChatLogSink)? {
        get { lock.withLock { _sink } }
        set { lock.withLock { _sink = newValue } }
    }

    /// The minimum level delivered. Defaults to ``CometChatLogLevel/info``.
    public static var minimumLevel: CometChatLogLevel {
        get { lock.withLock { _minimumLevel } }
        set { lock.withLock { _minimumLevel = newValue } }
    }

    private static let lock = OSAllocatedUnfairLock()
    nonisolated(unsafe) private static var _sink: (any CometChatLogSink)?
    nonisolated(unsafe) private static var _minimumLevel: CometChatLogLevel = .info

    /// Emit an event. Cheap when no sink is set — the arguments are `@autoclosure`
    /// so nothing is built for a log nobody receives.
    ///
    /// `package`, deliberately — the Kit's modules report through it, an app cannot.
    /// This is the Kit reporting on itself; an app that could emit through it would
    /// make the stream untrustworthy as evidence.
    package static func emit(
        _ level: CometChatLogLevel,
        _ category: CometChatLogCategory,
        _ message: @autoclosure () -> String,
        _ fields: @autoclosure () -> [CometChatLogEvent.Field] = []
    ) {
        let (sink, minimum) = lock.withLock { (_sink, _minimumLevel) }
        guard let sink, level >= minimum else { return }
        sink.receive(
            CometChatLogEvent(level: level, category: category,
                              message: message(), fieldList: fields())
        )
    }
}

// MARK: - Sink

/// Receives the Kit's events. Implement this to route them wherever you already
/// send diagnostics.
///
/// `receive` may be called from any thread, including inside an SDK callback on a
/// background queue. Do not hop to the main actor to handle it and do not block —
/// buffer and drain on your own schedule.
public protocol CometChatLogSink: Sendable {
    func receive(_ event: CometChatLogEvent)
}

/// Writes to the unified system log via `os.Logger`, one logger per category.
///
/// A reasonable default for local debugging: it is off unless assigned, honours
/// the system's log levels, and never writes user content because the events do
/// not carry any.
public struct CometChatOSLogSink: CometChatLogSink {
    private let subsystem: String
    public init(subsystem: String = "com.cometchat.uikit") { self.subsystem = subsystem }

    public func receive(_ event: CometChatLogEvent) {
        let logger = Logger(subsystem: subsystem, category: event.category.rawValue)
        let line = event.fields.isEmpty
            ? event.message
            : "\(event.message) — \(event.fields.map { "\($0.key)=\($0.value)" }.sorted().joined(separator: " "))"
        switch event.level {
        case .debug:   logger.debug("\(line, privacy: .public)")
        case .info:    logger.info("\(line, privacy: .public)")
        case .warning: logger.warning("\(line, privacy: .public)")
        case .error:   logger.error("\(line, privacy: .public)")
        }
    }
}

// MARK: - Event

public enum CometChatLogLevel: Int, Comparable, Sendable, CustomStringConvertible {
    case debug, info, warning, error
    public static func < (a: Self, b: Self) -> Bool { a.rawValue < b.rawValue }
    public var description: String {
        switch self {
        case .debug: "debug"; case .info: "info"; case .warning: "warning"; case .error: "error"
        }
    }
}

/// What part of the Kit spoke. Categories exist so an integrator can filter to
/// the subsystem a ticket is about instead of reading everything.
public enum CometChatLogCategory: String, Sendable {
    /// `initialize`, `login`, `logout` — never the credentials involved.
    case session
    /// Registration and removal of SDK listeners. The single most useful category:
    /// a realtime layer that never registered looks exactly like a quiet account.
    case listeners
    /// Fetching and pagination — page numbers and counts, never rows.
    case data
    /// Realtime events arriving and what the store did with them.
    case realtime
    /// State transitions the UI will render.
    case state
}

public struct CometChatLogEvent: Sendable {
    public let level: CometChatLogLevel
    public let category: CometChatLogCategory
    public let message: String
    /// Structured, so a sink can index rather than regex a sentence.
    public let fields: [String: String]

    /// A field that is safe to record.
    ///
    /// Being an enum rather than a free dictionary is the point: it is the
    /// mechanism that stops message text becoming a log line six components from
    /// now. Adding a case is a deliberate act with a reviewer attached.
    public enum Field: Sendable {
        case count(Int)
        case page(Int)
        case errorCode(String)
        case listenerID(String)
        case duration(ms: Int)
        case state(String)
        case flag(String, Bool)
        /// A hashed identifier. Correlates within a session; not a stable handle
        /// on a person. Never pass a name, an email or message text.
        case id(String)

        var pair: (String, String) {
            switch self {
            case .count(let n):        ("count", "\(n)")
            case .page(let n):         ("page", "\(n)")
            case .errorCode(let c):    ("error_code", c)
            case .listenerID(let i):   ("listener_id", i)
            case .duration(let ms):    ("duration_ms", "\(ms)")
            case .state(let s):        ("state", s)
            case .flag(let k, let v):  (k, "\(v)")
            case .id(let raw):         ("id", Self.hashed(raw))
            }
        }

        /// Truncated SHA-like digest via Swift's hasher. Enough to correlate two
        /// lines in one report, not enough to reverse or to join across reports —
        /// Swift seeds `Hasher` per process, which is exactly the property wanted.
        static func hashed(_ raw: String) -> String {
            var h = Hasher()
            h.combine(raw)
            return String(format: "%08x", UInt32(truncatingIfNeeded: h.finalize()))
        }
    }

    init(level: CometChatLogLevel, category: CometChatLogCategory,
         message: String, fieldList: [Field]) {
        self.level = level
        self.category = category
        self.message = message
        self.fields = Dictionary(fieldList.map(\.pair), uniquingKeysWith: { _, b in b })
    }
}

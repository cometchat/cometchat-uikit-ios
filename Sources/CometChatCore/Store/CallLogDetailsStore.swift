import Foundation
import Observation
import CometChatSDK

/// L2 — the Call Log details screen (plans/ios-uikit-v6-calls/CometChatCore.md §3.2). Android's
/// Kit has no such component; this follows v5's sample screen and its defects are not copied.
///
/// * **Participants** and **Recording** come from the log itself.
/// * **History** is a second `CallLogsStore`, listing calls with the counterpart — the user, or
///   the group — and it pages (v5's sample fetched one page only).
/// * The counterpart's Chat SDK `User` or `Group` is looked up for the header, as v5's
///   `goToCallLogDetail` did before opening the screen.
@MainActor
@Observable
public final class CallLogDetailsStore {

    public let callLog: ChatCallLog
    public let history: CallLogsStore
    /// The counterpart, once looked up — the header's subject.
    public private(set) var user: CometChatSDK.User?
    public private(set) var group: CometChatSDK.Group?
    /// The recordings, by id, whose download is running: v5 shows a spinner in the download
    /// button's place until it ends, saved or not (`CallRecordingTVC.swift` `configure(with:)`).
    package private(set) var downloadingRecordings: Set<String> = []

    @ObservationIgnored public var onError: ((CometChatError) -> Void)?

    @ObservationIgnored private let lookup: CallCounterpartLookup
    @ObservationIgnored private let isSeeded: Bool
    @ObservationIgnored private var hasStarted = false

    public convenience init(callLog: ChatCallLog, events: CometChatEvents = .shared) {
        self.init(callLog: callLog,
                  history: CallLogsStore(query: Self.historyQuery(for: callLog),
                                         enableListeners: false, events: events),
                  lookup: .chatSDK)
    }

    init(callLog: ChatCallLog, history: CallLogsStore, lookup: CallCounterpartLookup) {
        self.callLog = callLog
        self.history = history
        self.lookup = lookup
        self.isSeeded = false
    }

    /// A store pinned to a log and a history state: it fetches and looks up nothing.
    public init(seeded callLog: ChatCallLog, history: CallLogsState) {
        self.callLog = callLog
        self.history = CallLogsStore(seeded: history)
        self.lookup = .none
        self.isSeeded = true
    }

    /// The calls with this log's counterpart: by `guid` for a group, by `uid` otherwise.
    public static func historyQuery(for callLog: ChatCallLog) -> CallLogsQuery {
        let counterpart = callLog.counterpart
        return counterpart.isGroup
            ? CallLogsQuery(guid: counterpart.id, category: callLog.category)
            : CallLogsQuery(uid: counterpart.id, category: callLog.category)
    }

    /// History page one and the counterpart lookup. Idempotent.
    public func start() {
        guard !isSeeded, !hasStarted else { return }
        hasStarted = true
        history.start()
        let counterpart = callLog.counterpart
        let lookup = self.lookup
        Task { [weak self] in
            if counterpart.isGroup {
                switch await lookup.group(counterpart.id) {
                case .success(let group): self?.group = group.value
                case .failure(let error): self?.onError?(error)
                }
            } else {
                switch await lookup.user(counterpart.id) {
                case .success(let user): self?.user = user.value
                case .failure(let error): self?.onError?(error)
                }
            }
        }
    }

    /// Marks a recording's download as running, until `recordingDownloadEnded`.
    package func recordingDownloadStarted(_ id: String) { downloadingRecordings.insert(id) }

    package func recordingDownloadEnded(_ id: String) { downloadingRecordings.remove(id) }
}

/// The Chat SDK lookups behind the details header, injectable for tests. `package` for the UIKit
/// call log, which looks the counterpart up before `goToCallLogDetail`, as v5's did.
@MainActor
package struct CallCounterpartLookup {
    var user: @MainActor (_ uid: String) async -> Result<SDKBox<CometChatSDK.User>, CometChatError>
    var group: @MainActor (_ guid: String) async -> Result<SDKBox<CometChatSDK.Group>, CometChatError>

    /// The user, on the main actor.
    package func lookUpUser(_ uid: String) async -> Result<CometChatSDK.User, CometChatError> {
        await user(uid).map(\.value)
    }

    /// The group, on the main actor.
    package func lookUpGroup(_ guid: String) async -> Result<CometChatSDK.Group, CometChatError> {
        await group(guid).map(\.value)
    }

    package static var chatSDK: CallCounterpartLookup {
        CallCounterpartLookup(user: { await ChatLookups.user($0) }, group: { await ChatLookups.group($0) })
    }

    static var none: CallCounterpartLookup {
        CallCounterpartLookup(user: { _ in .failure(.unknown) }, group: { _ in .failure(.unknown) })
    }
}

/// Not actor-isolated, so the SDK's callbacks are not either.
enum ChatLookups {
    static func user(_ uid: String) async -> Result<SDKBox<CometChatSDK.User>, CometChatError> {
        await awaitCallback(timeout: .seconds(20), fallback: .failure(.unknown)) { resume in
            CometChat.getUser(UID: uid, onSuccess: { user in
                if let user { resume(.success(SDKBox(user))) } else { resume(.failure(.unknown)) }
            }, onError: { error in
                resume(.failure(CometChatError(error)))
            })
        }
    }

    static func group(_ guid: String) async -> Result<SDKBox<CometChatSDK.Group>, CometChatError> {
        await awaitCallback(timeout: .seconds(20), fallback: .failure(.unknown)) { resume in
            CometChat.getGroup(GUID: guid, onSuccess: { group in
                resume(.success(SDKBox(group)))
            }, onError: { error in
                resume(.failure(CometChatError(error)))
            })
        }
    }
}

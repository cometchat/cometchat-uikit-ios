import Foundation
import Observation
import CometChatSDK
import CometChatCore

/// Whether I have blocked the person a one-to-one thread is with — the thread screens' answer to
/// "composer or blocked bar?". Pure, so the ordering rules are tested without an SDK.
///
/// A thread opens with the user object its chat was opened with, which is as old as that chat: a
/// block made since (from the details, or the chat's own bar) is not in it. So the screen asks
/// again, and listens for blocks and unblocks from then on. The two answers can cross: a fetch
/// sent before a block can come back after it, so **a live event is always newer than a fetch**
/// and a fetch never overwrites one.
public struct ThreadBlockState: Equatable, Sendable {
    /// I have blocked the other person: the composer gives way to the blocked bar.
    public private(set) var isBlockedByMe: Bool
    private var heardLiveEvent = false

    /// `initially`: what the user object the thread was opened with says.
    public init(initially: Bool) {
        isBlockedByMe = initially
    }

    /// A block or unblock the app reported while the screen was open. Always applied.
    public mutating func applyLive(blockedByMe: Bool) {
        isBlockedByMe = blockedByMe
        heardLiveEvent = true
    }

    /// What a fetch of the user said. Applied unless a live event has arrived since the screen
    /// opened — that one is newer, whenever the fetch was sent.
    public mutating func applyFetched(blockedByMe: Bool) {
        guard !heardLiveEvent else { return }
        isBlockedByMe = blockedByMe
    }
}

/// A one-to-one thread's view of the block, for the thread screens of both toolkits: the opening
/// state, the user fetched again, and every block and unblock of this uid on the Kit's event bus.
/// A group thread has no user, so it never changes and starts nothing.
///
/// Like the main chat, only **my** block matters: when the other person has blocked me the chat
/// keeps its composer, and so does the thread.
@MainActor
@Observable
public final class ThreadBlock {
    public private(set) var state: ThreadBlockState
    /// I have blocked the other person.
    public var isBlockedByMe: Bool { state.isBlockedByMe }
    /// Called after every change of ``isBlockedByMe`` — the UIKit screen's redraw. SwiftUI reads
    /// the property instead.
    @ObservationIgnored public var onChange: (@MainActor (Bool) -> Void)?

    @ObservationIgnored private let uid: String?
    @ObservationIgnored private let bus: CometChatEvents
    @ObservationIgnored private let currentBlockedByMe: @Sendable (String) async -> Bool?
    @ObservationIgnored private var events: Task<Void, Never>?
    @ObservationIgnored private var fetch: Task<Void, Never>?

    /// - Parameter user: the thread's one-to-one counterpart, or `nil` for a group.
    public convenience init(user: CometChatSDK.User?) {
        self.init(user: user, bus: .shared, currentBlockedByMe: Self.fetchBlockedByMe)
    }

    /// `bus` and `currentBlockedByMe` are the tests' seams: an isolated bus, and a fetch they
    /// answer when they choose.
    init(user: CometChatSDK.User?, bus: CometChatEvents,
         currentBlockedByMe: @escaping @Sendable (String) async -> Bool?) {
        uid = user?.uid
        self.bus = bus
        self.currentBlockedByMe = currentBlockedByMe
        state = ThreadBlockState(initially: user?.blockedByMe ?? false)
    }

    deinit {
        events?.cancel()
        fetch?.cancel()
    }

    /// Subscribes to the bus, **then** asks the SDK for the user: an event that lands while the
    /// request is out is already buffered, and wins over its answer.
    public func start() {
        guard let uid, events == nil else { return }
        let users = bus.userEvents
        events = Task { [weak self] in
            for await event in users {
                // The case is the fact; the user object's flag is incidental — an integrator can
                // emit these events with a user whose `blockedByMe` was never updated.
                switch event {
                case .userBlocked(let user):
                    guard user.uid == uid else { continue }
                    self?.change { $0.applyLive(blockedByMe: true) }
                case .userUnblocked(let user):
                    guard user.uid == uid else { continue }
                    self?.change { $0.applyLive(blockedByMe: false) }
                @unknown default:
                    break
                }
            }
        }
        let currentBlockedByMe = currentBlockedByMe
        fetch = Task { [weak self] in
            guard let blocked = await currentBlockedByMe(uid) else { return }
            self?.change { $0.applyFetched(blockedByMe: blocked) }
        }
    }

    /// Returns once the fetch has been applied (or has failed) — tests only.
    func settled() async {
        await fetch?.value
    }

    public func stop() {
        events?.cancel(); events = nil
        fetch?.cancel(); fetch = nil
    }

    private func change(_ update: (inout ThreadBlockState) -> Void) {
        let before = state.isBlockedByMe
        update(&state)
        if state.isBlockedByMe != before { onChange?(state.isBlockedByMe) }
    }

    /// `nil` when the SDK cannot say — the opening state stands. Resumes with a `Bool`, which is
    /// `Sendable`, so nothing SDK-owned crosses the SDK's queue.
    private nonisolated static func fetchBlockedByMe(uid: String) async -> Bool? {
        await withCheckedContinuation { (continuation: CheckedContinuation<Bool?, Never>) in
            CometChat.getUser(UID: uid,
                              onSuccess: { continuation.resume(returning: $0?.blockedByMe) },
                              onError: { _ in continuation.resume(returning: nil) })
        }
    }
}

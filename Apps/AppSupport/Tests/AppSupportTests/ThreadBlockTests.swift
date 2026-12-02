import Testing
import CometChatSDK
import CometChatCore
@testable import AppSupport

/// **A thread follows the block** (ENG-41366, ENG-41367). The thread opens with the user its chat
/// was opened with — `blockedByMe` as it was before any block since — so it asks again, and a
/// block or unblock while it is open arrives as an event. What the person sees is `isBlockedByMe`:
/// true is the blocked bar, false the composer.
@Suite("Thread block — the composer follows my block of the other person")
struct ThreadBlockTests {

    @Test("A thread opened from a stale, unblocked user shows the blocked bar once the fetch says blocked")
    func staleOpeningStateIsCorrectedByTheFetch() {
        var state = ThreadBlockState(initially: false)
        #expect(!state.isBlockedByMe)
        state.applyFetched(blockedByMe: true)
        #expect(state.isBlockedByMe)
    }

    @Test("A thread opened blocked and fetched unblocked shows the composer")
    func fetchCanUnblock() {
        var state = ThreadBlockState(initially: true)
        state.applyFetched(blockedByMe: false)
        #expect(!state.isBlockedByMe)
    }

    @Test("A block while the thread is open shows the blocked bar")
    func liveBlock() {
        var state = ThreadBlockState(initially: false)
        state.applyLive(blockedByMe: true)
        #expect(state.isBlockedByMe)
    }

    @Test("An unblock while the thread is open brings the composer back")
    func liveUnblock() {
        var state = ThreadBlockState(initially: true)
        state.applyLive(blockedByMe: false)
        #expect(!state.isBlockedByMe)
    }

    @Test("A fetch sent before a block, answered after it, does not undo the block")
    func fetchNeverOverwritesALiveBlock() {
        var state = ThreadBlockState(initially: false)
        state.applyLive(blockedByMe: true)
        state.applyFetched(blockedByMe: false)
        #expect(state.isBlockedByMe)
    }

    @Test("A fetch sent before an unblock, answered after it, does not undo the unblock")
    func fetchNeverOverwritesALiveUnblock() {
        var state = ThreadBlockState(initially: true)
        state.applyLive(blockedByMe: false)
        state.applyFetched(blockedByMe: true)
        #expect(!state.isBlockedByMe)
    }

    @Test("The newest live event wins: block, unblock, block")
    func newestLiveEventWins() {
        var state = ThreadBlockState(initially: false)
        state.applyLive(blockedByMe: true)
        state.applyLive(blockedByMe: false)
        #expect(!state.isBlockedByMe)
        state.applyLive(blockedByMe: true)
        #expect(state.isBlockedByMe)
    }

    @Test("A group thread has no user: never blocked, and starting it changes nothing")
    @MainActor
    func groupThreadIsNeverBlocked() {
        let block = ThreadBlock(user: nil)
        #expect(!block.isBlockedByMe)
        block.start()
        #expect(!block.isBlockedByMe)
        block.stop()
    }

    // MARK: The model, on an isolated bus

    private func user(_ uid: String, blockedByMe: Bool) -> CometChatSDK.User {
        let user = CometChatSDK.User(uid: uid, name: uid)
        user.blockedByMe = blockedByMe
        return user
    }

    /// What the model reports as it changes — read in order, so a test awaits each change.
    @MainActor
    private func changes(of block: ThreadBlock) -> AsyncStream<Bool> {
        let (stream, continuation) = AsyncStream.makeStream(of: Bool.self)
        block.onChange = { continuation.yield($0) }
        return stream
    }

    @Test("Opened from a stale unblocked user, the thread shows the blocked bar when the SDK says blocked")
    @MainActor
    func fetchedBlockReachesTheScreen() async {
        let block = ThreadBlock(user: user("peer", blockedByMe: false), bus: CometChatEvents(),
                                currentBlockedByMe: { _ in true })
        #expect(!block.isBlockedByMe)
        var seen = changes(of: block).makeAsyncIterator()
        block.start()
        #expect(await seen.next() == true)
        #expect(block.isBlockedByMe)
    }

    @Test("A block heard while the thread is open shows the blocked bar, and an unblock brings the composer back")
    @MainActor
    func liveBlockThenUnblock() async {
        let bus = CometChatEvents()
        let peer = user("peer", blockedByMe: false)
        let block = ThreadBlock(user: peer, bus: bus, currentBlockedByMe: { _ in nil })
        var seen = changes(of: block).makeAsyncIterator()
        block.start()

        peer.blockedByMe = true
        bus.emitUserEvent(.userBlocked(user: peer))
        #expect(await seen.next() == true)
        #expect(block.isBlockedByMe)

        peer.blockedByMe = false
        bus.emitUserEvent(.userUnblocked(user: peer))
        #expect(await seen.next() == false)
        #expect(!block.isBlockedByMe)
    }

    @Test("A fetch sent before a block and answered after it does not undo the block")
    @MainActor
    func slowFetchDoesNotOverwriteALiveBlock() async {
        let bus = CometChatEvents()
        let peer = user("peer", blockedByMe: false)
        let (gate, release) = AsyncStream.makeStream(of: Void.self)
        // The SDK's answer is "not blocked" — the state before the block — and arrives late.
        let block = ThreadBlock(user: peer, bus: bus, currentBlockedByMe: { _ in
            for await _ in gate { break }
            return false
        })
        var seen = changes(of: block).makeAsyncIterator()
        block.start()

        peer.blockedByMe = true
        bus.emitUserEvent(.userBlocked(user: peer))
        #expect(await seen.next() == true)

        release.yield()
        await block.settled()
        #expect(block.isBlockedByMe)
    }

    /// The first change the model reports, or `nil` if none arrives — so a regression fails the
    /// test instead of hanging it.
    private func firstChange(_ stream: AsyncStream<Bool>) async -> Bool? {
        await withTaskGroup(of: Bool?.self) { group in
            group.addTask { await stream.first { _ in true } }
            group.addTask {
                try? await Task.sleep(for: .seconds(2))
                return nil
            }
            let result = await group.next() ?? nil
            group.cancelAll()
            return result
        }
    }

    @Test("A block event is a block even when its user object still says unblocked")
    @MainActor
    func blockedEventWinsOverStaleUserFlag() async {
        let bus = CometChatEvents()
        let peer = user("peer", blockedByMe: false)
        let block = ThreadBlock(user: peer, bus: bus, currentBlockedByMe: { _ in nil })
        let stream = changes(of: block)
        block.start()

        bus.emitUserEvent(.userBlocked(user: peer))   // `peer.blockedByMe` is still false
        #expect(await firstChange(stream) == true)
        #expect(block.isBlockedByMe)
    }

    @Test("An unblock event is an unblock even when its user object still says blocked")
    @MainActor
    func unblockedEventWinsOverStaleUserFlag() async {
        let bus = CometChatEvents()
        let peer = user("peer", blockedByMe: true)
        let block = ThreadBlock(user: peer, bus: bus, currentBlockedByMe: { _ in nil })
        let stream = changes(of: block)
        block.start()

        bus.emitUserEvent(.userUnblocked(user: peer))   // `peer.blockedByMe` is still true
        #expect(await firstChange(stream) == false)
        #expect(!block.isBlockedByMe)
    }

    @Test("A block of someone else is not this thread's")
    @MainActor
    func otherUsersEventsAreIgnored() async {
        let bus = CometChatEvents()
        let block = ThreadBlock(user: user("peer", blockedByMe: false), bus: bus, currentBlockedByMe: { _ in false })
        var seen = changes(of: block).makeAsyncIterator()
        block.start()

        bus.emitUserEvent(.userBlocked(user: user("someone-else", blockedByMe: true)))
        let peer = user("peer", blockedByMe: true)
        bus.emitUserEvent(.userBlocked(user: peer))
        // The first change heard is the peer's, not the other user's.
        #expect(await seen.next() == true)
        #expect(block.isBlockedByMe)
    }
}

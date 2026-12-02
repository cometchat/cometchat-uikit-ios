import UIKit

/// The screen kept on while a placed call rings — Android's `keepScreenOn` on its outgoing screen
/// (KO:345-348). WS-07 OC-6.
///
/// Holds are counted across screens. The first hold saves the app's own `isIdleTimerDisabled`
/// and sets it; the last release puts that saved value back — never a forced `false`, so an app
/// that keeps its screen on itself keeps it on. In the call nothing holds: calls-core keeps the
/// screen on from the conference's join (its `KeepAwake` module, on `joined` / `restored`) — and
/// a placed call's prepared session joins while it still rings. So an answered call **hands
/// off**: the last hold lets go without writing, or restoring the app's value would switch the
/// screen's keep-awake off in the call (seen on the simulator, 2026-11-03).
@MainActor
package final class CallKeepAwake {

    /// A `var` so the toolkits' tests can put a fake switch in; the app never replaces it.
    package static var shared = CallKeepAwake()

    private var holds = 0
    private var saved = false
    /// The app's idle-timer switch — injectable, so tests never touch the real one.
    private let read: @MainActor () -> Bool
    private let write: @MainActor (Bool) -> Void

    package convenience init() {
        self.init(read: { UIApplication.shared.isIdleTimerDisabled },
                  write: { UIApplication.shared.isIdleTimerDisabled = $0 })
    }

    init(read: @escaping @MainActor () -> Bool, write: @escaping @MainActor (Bool) -> Void) {
        self.read = read
        self.write = write
    }

    package func hold() {
        if holds == 0 {
            saved = read()
            write(true)
        }
        holds += 1
    }

    package func release() {
        guard holds > 0 else { return }
        holds -= 1
        if holds == 0 { write(saved) }
    }

    /// The call was answered: let go without writing — calls-core keeps the screen on now.
    package func handOff() {
        guard holds > 0 else { return }
        holds -= 1
    }

    /// One screen's hold: setting it twice holds once, and clearing it releases only what it held.
    @MainActor
    package final class Hold {
        private let keeper: CallKeepAwake
        package private(set) var isHeld = false

        package init(_ keeper: CallKeepAwake = .shared) { self.keeper = keeper }

        /// `handingOff`: the hold ends because the call was answered (see ``CallKeepAwake/handOff()``).
        package func set(_ on: Bool, handingOff: Bool = false) {
            guard on != isHeld else { return }
            isHeld = on
            if on { keeper.hold() } else if handingOff { keeper.handOff() } else { keeper.release() }
        }
    }
}

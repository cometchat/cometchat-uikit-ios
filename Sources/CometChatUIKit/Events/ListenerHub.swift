import UIKit
import SwiftUI
import CometChatCore

/// One v5 bus's listeners, and the task that feeds them from the Core bus.
///
/// v5 kept a weak, id-keyed listener table per bus; so does this. When the first
/// listener is added, one task subscribes to the family on ``CometChatEvents/shared``
/// and hands each event to every listener; when the last is removed, the task ends.
/// So there is one bus, and this toolkit's buses are a view of it.
@MainActor
final class ListenerHub<Event> {
    private let listeners = NSMapTable<NSString, AnyObject>(keyOptions: .strongMemory, valueOptions: .weakMemory)
    private let stream: @MainActor (CometChatEvents) -> AsyncStream<Event>
    private let dispatch: @MainActor (AnyObject, Event) -> Void
    private var pump: Task<Void, Never>?

    init(stream: @escaping @MainActor (CometChatEvents) -> AsyncStream<Event>,
         dispatch: @escaping @MainActor (AnyObject, Event) -> Void) {
        self.stream = stream
        self.dispatch = dispatch
    }

    func add(_ id: String, _ listener: AnyObject) {
        listeners.setObject(listener, forKey: id as NSString)
        guard pump == nil else { return }
        let events = stream(.shared)   // subscribed now, not when the task first runs
        pump = Task { @MainActor [weak self] in
            for await event in events { self?.deliver(event) }
        }
    }

    func remove(_ id: String) {
        listeners.removeObject(forKey: id as NSString)
        if liveListeners.isEmpty {
            pump?.cancel()
            pump = nil
        }
    }

    /// Whether the feeding task is running. For tests.
    var isRunning: Bool { pump != nil }

    private var liveListeners: [AnyObject] {
        listeners.objectEnumerator()?.allObjects as [AnyObject]? ?? []
    }

    private func deliver(_ event: Event) {
        // A snapshot, so a listener that adds or removes listeners while handling
        // an event cannot disturb the walk (v5's buses snapshot for the same reason).
        for listener in liveListeners { dispatch(listener, event) }
    }
}

/// v5's panel alignment is Android's `CustomUIPosition`.
public typealias UIAlignment = CustomUIPosition

/// A panel's content crosses toolkits as `Any` (Android's type). This toolkit
/// sends a `UIView` provider and reads either toolkit's.
enum PanelContent {
    static func provider(for view: UIView?) -> @MainActor () -> UIView {
        { view ?? UIView() }
    }

    @MainActor
    static func view(from content: Any) -> UIView? {
        if let provider = content as? @MainActor () -> UIView { return provider() }
        if let provider = content as? @MainActor () -> AnyView {
            return UIHostingController(rootView: provider()).view
        }
        return nil
    }
}

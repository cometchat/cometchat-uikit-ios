// One import for integrators of the UIKit toolkit.
//
// `CometChatCore` holds `CometChatSession`, the theme and the value types both
// toolkits share. Without this re-export every UIKit file would import two modules
// to initialise the Kit or name a `ChatConversation` — a papercut on every file, for
// a split that serves our architecture rather than theirs. `CometChatSwiftUI` makes
// the same promise to SwiftUI integrators.
//
// NOTE: `@_exported` is an underscored, officially unsupported attribute. It is a
// deliberate bet, recorded here rather than left invisible: if it ever changes
// behaviour, consumers need a second import and we owe them a migration note.
@_exported import CometChatCore

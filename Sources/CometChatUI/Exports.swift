// One import for integrators.
//
// `CometChatCore` holds the value types and the state machine shared by both
// toolkits (master §5.7). Without this re-export every consumer would import two
// modules to name a `ChatConversation` — a papercut on every file, for a split that
// is our architecture's business, not theirs.
//
// NOTE: `@_exported` is an underscored, officially unsupported attribute. It is a
// deliberate bet, recorded here rather than left invisible: if it ever changes
// behaviour, consumers need a second import and we owe them a migration note.
@_exported import CometChatCore

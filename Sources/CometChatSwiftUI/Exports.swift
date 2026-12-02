// One import for integrators of the connected SwiftUI toolkit.
//
// `CometChatSwiftUI` renders `CometChatUI` components against `CometChatCore`'s
// state. Re-exporting both means an integrator writes one import, not three, for
// a module split that serves our architecture rather than theirs.
@_exported import CometChatCore
@_exported import CometChatUI

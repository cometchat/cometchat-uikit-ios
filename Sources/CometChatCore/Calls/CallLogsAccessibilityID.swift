/// The call-log list's accessibility identifiers — one source for the SwiftUI and UIKit lists, so
/// a UI test drives either with the same names (ENG-40948).
package enum CallLogsAccessibilityID {
    /// A log's row: the element a tap opens the details from.
    package static let row = "cometchat.callLogs.row"
    package static let callBack = "cometchat.callLogs.callBack"
    package static let shimmer = "cometchat.callLogs.shimmer"
    package static let pagingFooter = "cometchat.callLogs.pagingFooter"

    /// The direction icon: `incoming`, `outgoing` or `missed`.
    package static func direction(_ direction: String) -> String { "cometchat.callLogs.direction.\(direction)" }
}

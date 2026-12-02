/// The create-poll form's accessibility identifiers — one source for the SwiftUI and UIKit forms,
/// so a UI test drives either with the same names (ENG-40948).
package enum CreatePollAccessibilityID {
    package static let question = "cometchat.createPoll.question"
    package static let send = "cometchat.createPoll.send"
    package static let cancel = "cometchat.createPoll.cancel"
    package static let error = "cometchat.createPoll.error"
    package static let progress = "cometchat.createPoll.progress"

    /// The answer field at `index`, from 0.
    package static func option(_ index: Int) -> String { "cometchat.createPoll.option.\(index)" }
}

import SwiftUI
import CometChatCore

extension Image {
    /// One of the Kit's images, from Core's asset catalog (appearance spec §3), in the
    /// rendering its imageset declares.
    public init(_ asset: CometChatAsset) {
        self.init(asset.rawValue, bundle: CometChatAsset.bundle)
    }
}

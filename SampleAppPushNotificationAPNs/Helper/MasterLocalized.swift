//
//  MasterLocalized.swift
//  CometChatPushNotificationSampleApp
//

import Foundation
import CometChatUIKitSwift

extension String {

    /// A master-app string: the kit's lookup first (it follows the language picked for the kit),
    /// then master-app's own English table, so a language without a translation shows
    /// English and never the raw key.
    func masterLocalized() -> String {
        let localized = localize()
        if localized != self { return localized }
        if let path = Bundle.main.path(forResource: "en", ofType: "lproj"), let english = Bundle(path: path) {
            return english.localizedString(forKey: self, value: self, table: nil)
        }
        return self
    }
}

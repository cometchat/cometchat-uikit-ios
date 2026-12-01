//
//  UISearchBar.swift
//  
//
//  Created by Pushpsen Airekar on 20/12/22.
//

import Foundation
import UIKit


private extension UIImage {
    
    static func imageWithColor(color: UIColor, size: CGSize) -> UIImage? {
        let rect = CGRect(x: 0, y: 0, width: size.width, height: size.height)
        UIGraphicsBeginImageContextWithOptions(size, false, 0)
        color.setFill()
        UIRectFill(rect)
        guard let image: UIImage = UIGraphicsGetImageFromCurrentImageContext() else {
            return nil
        }
        UIGraphicsEndImageContext()
        return image
    }
}

extension UISearchBar {

    /// Gives the cancel button the kit's localized title. UIKit creates the button only when
    /// editing begins, so this must run after that. Without it the button shows UIKit's
    /// "Cancel", localized by the iPhone language, not the language chosen in the app.
    /// Only a title UIKit drew is replaced: iOS 26 draws the button as an icon with no
    /// title, and giving it one would put text into that icon button.
    func applyKitCancelTitle() {
        guard let cancelButton = value(forKey: "cancelButton") as? UIButton,
              let current = cancelButton.title(for: .normal), !current.isEmpty else { return }
        cancelButton.setTitle("CANCEL".localize(), for: .normal)
    }
}

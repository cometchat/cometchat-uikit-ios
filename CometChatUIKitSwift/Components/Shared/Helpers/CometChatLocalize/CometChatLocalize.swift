//
//  CometChatListBase.swift
 
//  Created by CometChat Inc. on 22/12/21.
//  Copyright ©  2022 CometChat Inc. All rights reserved.

// MARK: - Importing Frameworks.
import Foundation

/**
 `Language` is an enum which is being used for setting the different launguage for UI Kit.
 - Author: CometChat Team
 - Copyright:  ©  2022 CometChat Inc.
 */
public enum Language : String {
    
    /// Specifies an enum value where in this case the language will be `german`
    case german = "de";
    /// Specifies an enum value where in this case the language will be `arabic`
    case arabic = "ar";
    /// Specifies an enum value where in this case the language will be `chinese_taiwan`
    case chinese_taiwan = "zh-TW";
    /// Specifies an enum value where in this case the language will be `english`
    case english = "en";
    /// Specifies an enum value where in this case the language will be `spanish`
    case spanish = "es";
    /// Specifies an enum value where in this case the language will be `malay`
    case malay = "ms";
    /// Specifies an enum value where in this case the language will be `swedish`
    case swedish = "sv";
    /// Specifies an enum value where in this case the language will be `hungarian`
    case hungarian = "hu";
    /// Specifies an enum value where in this case the language will be `lithuanian`
    case lithuanian = "lt";
    /// Specifies an enum value where in this case the language will be `russian`
    case russian = "ru";
    /// Specifies an enum value where in this case the language will be `french`
    case french = "fr";
    /// Specifies an enum value where in this case the language will be `portuguese`
    case portuguese = "pt";
    /// Specifies an enum value where in this case the language will be `hindi`
    case hindi = "hi";
    /// Specifies an enum value where in this case the language will be `chinese`
    case chinese = "zh";
    
    case english_uk = "en-GB";
    
    case dutch = "nl";
    
    case japanese = "ja";
    
    case korean = "ko";
    
    case turkish = "tr";
}

var bundleKey: UInt8 = 0


/**
 `CometChatListBase` is a subclass of UIViewController which will be the base class for all list controllers. Other view controllers will inherit this class to use their methods & properties. .
 - Author: CometChat Team
 - Copyright:  ©  2022 CometChat Inc.
 */
public class CometChatLocalize: Bundle {
    
    static var defaultlocale: Language = .english
    static var locale: String = Locale(identifier: UserDefaults.standard.stringArray(forKey: "AppleLanguages")?.first ?? "").languageCode ?? defaultlocale.rawValue
    
    
    /**
     This method will set the language specified by the user and it will set the language for all components used in the UI Kit.
     - Parameters:
     - locale: This specifies the language.
     - Author: CometChat Team
     - Copyright:  ©  2022 CometChat Inc.
     */
    public class func set(locale: Language) {
        set(locale: locale.rawValue)
    }
    
    public class func set(locale: String) {
        self.locale = locale
        UserDefaults.standard.set(locale, forKey: "lang")

        defer {
            object_setClass(CometChatUIKit.bundle, CometChatLocalize.self)
        }

        objc_setAssociatedObject(
            CometChatUIKit.bundle,
            &bundleKey,
            CometChatUIKit.bundle.path(forResource: locale, ofType: "lproj"),
            .OBJC_ASSOCIATION_RETAIN_NONATOMIC
        )
    }
    
    /**
     This method will set the language specified by the user and it will set the language for all components used in the UI Kit.
     - Author: CometChat Team
     - Copyright:  ©  2022 CometChat Inc.
     */
    public class func getLocale() -> String {
        // First check if user has explicitly set a language
        if let savedLang = UserDefaults.standard.value(forKey: "lang") as? String {
            return savedLang
        }
        
        // Get system language from preferred languages
        if let preferredLanguage = Locale.preferredLanguages.first {
            // Extract just the language code (e.g., "hi" from "hi-IN" or "hi-Deva-IN")
            let languageCode = Locale(identifier: preferredLanguage).languageCode ?? "en"
            return languageCode
        }
        
        // Fallback to Locale.current
        if #available(iOS 16, *) {
            let languageCode = Locale.current.language.languageCode?.identifier ?? "en"
            return languageCode
        } else {
            let languageCode = Locale.current.languageCode ?? "en"
            return languageCode
        }
    }
    
    
    
    public override func localizedString(forKey key: String, value: String?, table tableName: String?) -> String {
            guard let path = objc_getAssociatedObject(self, &bundleKey) as? String,
                  let bundle = Bundle(path: path) else {
                return super.localizedString(forKey: key, value: value, table: tableName)
            }
            return bundle.localizedString(forKey: key, value: value, table: tableName)
        }
}


extension String {
    
    public func localize() -> String {
        
        let lang = CometChatLocalize.getLocale()
        
        if let mainPath = Bundle.main.path(forResource: lang, ofType: "lproj"),
           let mainBundle = Bundle(path: mainPath) {
            let localizedString = NSLocalizedString(self, tableName: nil, bundle: mainBundle, value: "", comment: "")
            if localizedString != self {
                return localizedString
            }
        }
        
        if let sdkPath = CometChatUIKit.bundle.path(forResource: lang, ofType: "lproj"),
           let sdkBundle = Bundle(path: sdkPath) {
            let localizedString = NSLocalizedString(self, tableName: nil, bundle: sdkBundle, value: "", comment: "")
            if localizedString != self {
                return localizedString
            }
        }

        if let enPath = CometChatUIKit.bundle.path(forResource: CometChatLocalize.locale, ofType: "lproj"),
           let enBundle = Bundle(path: enPath) {
            return NSLocalizedString(self, tableName: nil, bundle: enBundle, value: self, comment: "")
        }

        return self
    }
}

extension String {

    var isLocalized: Bool {
        return localize() != self
    }

    func localize(parameter: CVarArg? = nil) -> String {
        if let parameter = parameter {
            return String(format: NSLocalizedString(self, comment: ""), parameter)
        }
        else {
            return NSLocalizedString(self, comment: "")
        }
    }

    func localize(parameter0: CVarArg, parameter1: CVarArg) -> String {
        return String(format: NSLocalizedString(self, comment: ""), parameter0, parameter1)
    }

}

// MARK: - Locale-aware numbers and bidi isolation (ENG-41306)

extension CometChatLocalize {

    /// The locale the kit formats dates, times and numbers with: the language the kit shows its
    /// strings in (`getLocale()`). Arabic gets the Arabic-Indic numbering system explicitly,
    /// because the system's plain `ar` locale can format with Western digits, while Arabic
    /// strings are expected to show `٤:٥٦` rather than `4:56`.
    static var formattingLocale: Locale {
        let code = getLocale()
        if Locale(identifier: code).languageCode == "ar" {
            return Locale(identifier: code + "@numbers=arab")
        }
        return Locale(identifier: code)
    }

    private static let arabicIndicDigits: [Character] = ["٠", "١", "٢", "٣", "٤", "٥", "٦", "٧", "٨", "٩"]

    /// `text` with its ASCII digits replaced by the kit locale's digits. Text without digits, and
    /// every language that writes Western digits, comes back unchanged.
    static func localizedDigits(_ text: String) -> String {
        guard Locale(identifier: getLocale()).languageCode == "ar" else { return text }
        return String(text.map { character -> Character in
            guard let digit = character.wholeNumberValue, character.isASCII else { return character }
            return arabicIndicDigits[digit]
        })
    }

    /// `number` written with the kit locale's digits.
    static func localizedNumber(_ number: Int) -> String {
        localizedDigits(String(number))
    }

    /// A count or limit for a localized template (`"%@ photos"`): the kit locale's digits,
    /// inside an isolate so the number keeps its own direction next to the words around it.
    static func isolatedNumber(_ value: Any) -> String {
        localizedDigits("\(value)").bidiIsolated
    }
}

extension String {

    /// The text inside a first-strong isolate (U+2068 ... U+2069), so a name, count or file name
    /// inserted into a sentence keeps its own direction and doesn't reorder the words around it.
    /// An empty string stays empty.
    var bidiIsolated: String {
        isEmpty ? self : "\u{2068}" + self + "\u{2069}"
    }

    /// This string with its digits in the kit locale's digits (see `CometChatLocalize.localizedDigits`).
    var withKitDigits: String {
        CometChatLocalize.localizedDigits(self)
    }
}

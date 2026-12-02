import Foundation

/// The account menu's version line, as Android's AI sample shows it: "V<name>(<code>)".
enum AccountInfo {
    static var versionLabel: String {
        let info = Bundle.main.infoDictionary
        let name = info?["CFBundleShortVersionString"] as? String ?? ""
        let code = info?["CFBundleVersion"] as? String ?? ""
        return "V\(name)(\(code))"
    }
}

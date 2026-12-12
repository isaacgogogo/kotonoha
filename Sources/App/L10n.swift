import Foundation

/// 多语言本地化入口
/// 源语言为简体中文（`zh-Hans`），所有界面与引擎文案均通过 `L10n.tr` 读取，
/// 译文统一存放在 `Resources/Localizable.xcstrings` 中。
enum L10n {
    private static let languageKey = "appLanguage"

    /// App 内语言覆盖；`nil` 或 `"system"` 表示跟随系统语言
    static var languageOverride: String? {
        get { UserDefaults.standard.string(forKey: languageKey) }
        set {
            if let newValue, !newValue.isEmpty, newValue != "system" {
                UserDefaults.standard.set(newValue, forKey: languageKey)
            } else {
                UserDefaults.standard.removeObject(forKey: languageKey)
            }
        }
    }

    /// 当前生效的本地化资源包
    static var activeBundle: Bundle {
        guard let code = languageOverride, !code.isEmpty, code != "system",
              let path = Bundle.main.path(forResource: code, ofType: "lproj"),
              let bundle = Bundle(path: path) else {
            return .main
        }
        return bundle
    }

    private static func lookup(_ key: String, defaultValue: String) -> String {
        let value = activeBundle.localizedString(forKey: key, value: defaultValue, table: nil)
        return (value.isEmpty || value == key) ? defaultValue : value
    }

    /// 无参数本地化文案
    static func tr(_ key: String, _ defaultValue: String) -> String {
        lookup(key, defaultValue: defaultValue)
    }

    /// 带占位符 `{0}`, `{1}` ... 的本地化文案
    static func tr(_ key: String, _ defaultValue: String, _ args: Any...) -> String {
        var result = lookup(key, defaultValue: defaultValue)
        for (index, arg) in args.enumerated() {
            result = result.replacingOccurrences(of: "{\(index)}", with: String(describing: arg))
        }
        return result
    }
}

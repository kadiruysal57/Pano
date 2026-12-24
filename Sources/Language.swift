import SwiftUI

enum AppLanguage: String, CaseIterable {
    case system, turkish = "tr", english = "en"

    func resolved(preferred: [String] = Locale.preferredLanguages) -> AppLanguage {
        guard self == .system else { return self }
        for identifier in preferred {
            switch Locale(identifier: identifier).language.languageCode?.identifier {
            case "tr": return .turkish
            case "en": return .english
            default: continue
            }
        }
        return .english
    }

    func callAsFunction(_ turkish: String, _ english: String) -> String {
        self == .turkish ? turkish : english
    }

    func steps(_ count: Int) -> String {
        self("\(count) adım", count == 1 ? "1 step" : "\(count) steps")
    }
}

private struct LanguageKey: EnvironmentKey {
    static let defaultValue = AppLanguage.system.resolved()
}

extension EnvironmentValues {
    var panoLanguage: AppLanguage {
        get { self[LanguageKey.self] }
        set { self[LanguageKey.self] = newValue }
    }
}

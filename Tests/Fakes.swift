import Foundation

// Bu türler yalnızca test hedefinde bulunur. Hiçbir sistem servisine bağlanılmaz.
enum Vault {
    enum LoadResult { case ok([Clip]), empty, failed(String) }
    static var saved: [Clip] = []
    static func load(_ ui: AppLanguage) -> LoadResult { .ok(saved) }
    static func save(_ clips: [Clip], _ ui: AppLanguage) -> String? { saved = clips; return nil }
}

enum Clipboard {
    static var concealed = false
    static var reads = 0
    private static var contents: String?
    static var text: String? {
        get { reads += 1; return contents }
        set { contents = newValue }
    }
    static var changeCount = 0
    static func write(_ step: Step) -> Int {
        text = step.value
        changeCount += 1
        return changeCount
    }
    static func clear() { text = nil; changeCount += 1 }
}

final class UserDefaults {
    static let standard = UserDefaults()
    private var values: [String: Any] = [:]
    func set(_ value: Any?, forKey key: String) { values[key] = value }
    func object(forKey key: String) -> Any? { values[key] }
    func bool(forKey key: String) -> Bool { values[key] as? Bool ?? false }
    func data(forKey key: String) -> Data? { values[key] as? Data }
}

struct HotKeyCenter {
    static let shared = HotKeyCenter()
    func register(_ slot: HotKeySlot, _ key: HotKey) -> Bool { true }
    func unregister(_ slot: HotKeySlot) {}
}

@MainActor
final class PasteWatcher {
    static var trusted = false
    static var requests = 0
    static func requestAccess() { requests += 1 }
    private static weak var active: PasteWatcher?
    private var callback: (@MainActor () -> Void)?
    var isRunning: Bool { callback != nil }
    static var monitoring: Bool { active?.isRunning == true }
    static var failStart = false
    static func simulatePaste() { active?.callback?() }

    func start(_ onPaste: @escaping @MainActor () -> Void) {
        stop()
        guard Self.trusted, !Self.failStart else { return }
        callback = onPaste
        Self.active = self
    }

    func stop() {
        if Self.active === self { Self.active = nil }
        callback = nil
    }
}

final class AppDelegate {
    func presentOverlay() {}
    func dismissOverlay() {}
    func refreshHUD() {}
}

@MainActor
final class QuickTap {
    private static var handler: ((Bool) -> Bool)?
    var isRunning: Bool { Self.handler != nil }
    static func press(escape: Bool = false) -> Bool { handler?(escape) ?? false }
    func start(_ action: @escaping (Bool) -> Bool) -> Bool {
        guard PasteWatcher.trusted else { return false }
        Self.handler = action
        return true
    }
    func stop() { Self.handler = nil }
}

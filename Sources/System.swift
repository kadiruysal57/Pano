import AppKit
import ApplicationServices
import Carbon.HIToolbox
import Security

// MARK: - Veri

struct Step: Codable, Identifiable, Equatable {
    var id = UUID()
    var label = ""
    var value = ""
    var secret = false
}

struct Clip: Codable, Identifiable, Equatable {
    var id = UUID()
    var title = ""
    var steps: [Step] = [Step()]
}

// MARK: - Anahtar Zinciri (tüm kartlar tek, şifreli kayıtta durur)

enum Vault {
    enum LoadResult {
        case ok([Clip])
        case empty
        case failed(String)
    }

    private static let base: [String: Any] = [
        kSecClass as String: kSecClassGenericPassword,
        kSecAttrService as String: "com.pano.kartlar",
        kSecAttrAccount as String: "kartlar",
    ]

    static func load(_ ui: AppLanguage) -> LoadResult {
        var query = base
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var out: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &out)
        if status == errSecItemNotFound { return .empty }
        guard status == errSecSuccess, let data = out as? Data else {
            return .failed(message(status))
        }
        do {
            return .ok(try JSONDecoder().decode([Clip].self, from: data))
        } catch {
            return .failed(ui("Kayıt okunamadı", "Could not read saved cards"))
        }
    }

    /// Hata varsa açıklamasını, yoksa nil döner.
    static func save(_ clips: [Clip], _ ui: AppLanguage) -> String? {
        guard let data = try? JSONEncoder().encode(clips) else { return ui("Kayıt hazırlanamadı", "Could not encode cards") }
        let change: [String: Any] = [kSecValueData as String: data]
        var status = SecItemUpdate(base as CFDictionary, change as CFDictionary)
        if status == errSecItemNotFound {
            var item = base
            item[kSecValueData as String] = data
            item[kSecAttrLabel as String] = ui("Pano kartları", "Pano cards")
            status = SecItemAdd(item as CFDictionary, nil)
        }
        return status == errSecSuccess ? nil : message(status)
    }

    private static func message(_ status: OSStatus) -> String {
        if let text = SecCopyErrorMessageString(status, nil) { return text as String }
        return "OSStatus \(status)"
    }
}

// MARK: - Sistem panosu

@MainActor
enum Clipboard {
    static var changeCount: Int { NSPasteboard.general.changeCount }
    static var concealed: Bool {
        NSPasteboard.general.types?.contains(.init("org.nspasteboard.ConcealedType")) == true
    }
    static var text: String? { NSPasteboard.general.string(forType: .string) }

    static func write(_ step: Step) -> Int {
        let board = NSPasteboard.general
        if step.secret {
            // Gizli değer iPhone/iPad'e Handoff ile gitmesin.
            _ = board.prepareForNewContents(with: .currentHostOnly)
        } else {
            _ = board.clearContents()
        }
        _ = board.setString(step.value, forType: .string)
        if step.secret {
            // Pano geçmişi tutan uygulamalara "bunu kaydetme" işareti.
            let concealed = NSPasteboard.PasteboardType("org.nspasteboard.ConcealedType")
            _ = board.setString("", forType: concealed)
        }
        return board.changeCount
    }

    static func clear() { _ = NSPasteboard.general.clearContents() }
}

// MARK: - Yapıştırılan metni adımlara ayırma

enum Parser {
    private static let secretWords = [
        "şifre", "sifre", "parola", "pass", "pwd", "key", "token", "secret", "anahtar",
    ]
    private static let secretPrefixes = [
        "ghp_", "gho_", "ghs_", "github_pat_", "glpat-", "sk-", "sk_", "xoxb-", "AKIA", "-----BEGIN",
    ]

    static func looksSecret(label: String, value: String) -> Bool {
        let low = label.lowercased()
        if secretWords.contains(where: { low.contains($0) }) { return true }
        return secretPrefixes.contains(where: { value.hasPrefix($0) })
    }

    static func canSplit(_ text: String) -> Bool {
        !text.contains("-----BEGIN") && lines(text).count > 1
    }

    static func split(_ text: String) -> [Step] {
        lines(text).map { line in
            let pair = labelled(line)
            let label = pair?.0 ?? ""
            let value = pair?.1 ?? line
            return Step(label: label, value: value, secret: looksSecret(label: label, value: value))
        }
    }

    /// Her satır "etiket: değer" biçimindeyse adımlara ayırır, değilse metne dokunmaz.
    static func smart(_ text: String) -> [Step] {
        let all = lines(text)
        if canSplit(text), all.count <= 10, all.allSatisfy({ labelled($0) != nil }) {
            return split(text)
        }
        return [Step(label: "", value: text, secret: looksSecret(label: "", value: text))]
    }

    private static func lines(_ text: String) -> [String] {
        text.components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
    }

    private static func labelled(_ line: String) -> (String, String)? {
        guard let range = line.range(of: ": ") else { return nil }
        let label = line[..<range.lowerBound].trimmingCharacters(in: .whitespaces)
        let value = line[range.upperBound...].trimmingCharacters(in: .whitespaces)
        guard !label.isEmpty, label.count <= 30, !value.isEmpty else { return nil }
        return (label, value)
    }
}

// MARK: - Genel kısayollar (izin gerektirmez)

struct HotKey: Codable, Equatable {
    var keyCode: UInt32
    var modifiers: UInt32
    var label: String

    static let defaultOpen = HotKey(keyCode: 9, modifiers: UInt32(optionKey), label: "⌥V")
    static let defaultNext = HotKey(keyCode: 11, modifiers: UInt32(optionKey), label: "⌥B")

    private static let functionKeys: [UInt16: String] = [
        122: "F1", 120: "F2", 99: "F3", 118: "F4", 96: "F5", 97: "F6", 98: "F7", 100: "F8",
        101: "F9", 109: "F10", 103: "F11", 111: "F12", 105: "F13", 107: "F14", 113: "F15",
    ]

    /// Tek başına harf kabul edilmez; ⌘/⌥/⌃ ya da bir F tuşu gerekir.
    static func from(_ event: NSEvent) -> HotKey? {
        let flags = event.modifierFlags
        var mods: UInt32 = 0
        var name = ""
        if flags.contains(.control) { mods |= UInt32(controlKey); name += "⌃" }
        if flags.contains(.option) { mods |= UInt32(optionKey); name += "⌥" }
        let strong = mods != 0 || flags.contains(.command)
        if flags.contains(.shift) { mods |= UInt32(shiftKey); name += "⇧" }
        if flags.contains(.command) { mods |= UInt32(cmdKey); name += "⌘" }

        if let fn = functionKeys[event.keyCode] {
            name += fn
        } else {
            guard strong else { return nil }
            if event.keyCode == 49 {
                name += "Space"
            } else {
                name += (event.charactersIgnoringModifiers ?? "?").uppercased()
            }
        }
        return HotKey(keyCode: UInt32(event.keyCode), modifiers: mods, label: name)
    }
}

enum HotKeySlot: UInt32, CaseIterable {
    case open = 1
    case next = 2
    case quick = 3

    var defaultsKey: String { "hotkey.\(self)" }
    var fallback: HotKey {
        switch self {
        case .open: return .defaultOpen
        case .next: return .defaultNext
        case .quick: return HotKey(keyCode: 9, modifiers: UInt32(optionKey | shiftKey), label: "⌥⇧V")
        }
    }

    var saved: HotKey {
        guard let data = UserDefaults.standard.data(forKey: defaultsKey),
              let key = try? JSONDecoder().decode(HotKey.self, from: data) else { return fallback }
        return key
    }

    func store(_ key: HotKey) {
        if let data = try? JSONEncoder().encode(key) {
            UserDefaults.standard.set(data, forKey: defaultsKey)
        }
    }
}

@MainActor
final class HotKeyCenter {
    static let shared = HotKeyCenter()

    var onFire: ((HotKeySlot) -> Void)?
    private var refs: [UInt32: EventHotKeyRef] = [:]
    private var installed = false

    func register(_ slot: HotKeySlot, _ key: HotKey) -> Bool {
        installHandler()
        unregister(slot)
        let id = EventHotKeyID(signature: OSType(0x50414E4F), id: slot.rawValue) // 'PANO'
        var ref: EventHotKeyRef?
        let status = RegisterEventHotKey(
            key.keyCode, key.modifiers, id, GetApplicationEventTarget(), 0, &ref)
        guard status == noErr, let ref = ref else { return false }
        refs[slot.rawValue] = ref
        return true
    }

    func unregister(_ slot: HotKeySlot) {
        if let ref = refs.removeValue(forKey: slot.rawValue) {
            _ = UnregisterEventHotKey(ref)
        }
    }

    fileprivate func fire(_ raw: UInt32) {
        if let slot = HotKeySlot(rawValue: raw) { onFire?(slot) }
    }

    private func installHandler() {
        guard !installed else { return }
        installed = true
        var spec = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        _ = InstallEventHandler(GetApplicationEventTarget(), { _, event, _ in
            var id = EventHotKeyID()
            _ = GetEventParameter(
                event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID),
                nil, MemoryLayout<EventHotKeyID>.size, nil, &id)
            let raw = id.id
            Task { @MainActor in HotKeyCenter.shared.fire(raw) }
            return noErr
        }, 1, &spec, nil, nil)
    }
}

// MARK: - ⌘V takibi (Erişilebilirlik izni ister, yalnızca sıra açıkken çalışır)

@MainActor
final class PasteWatcher {
    private var monitor: Any?
    var isRunning: Bool { monitor != nil }

    static var trusted: Bool { AXIsProcessTrusted() }

    static func requestAccess() {
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true]
        _ = AXIsProcessTrustedWithOptions(options as CFDictionary)
    }

    static func openAccessibilitySettings() -> Bool {
        guard let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") else { return false }
        return NSWorkspace.shared.open(url)
    }

    func start(_ onPaste: @escaping @MainActor () -> Void) {
        stop()
        monitor = NSEvent.addGlobalMonitorForEvents(matching: .keyDown) { event in
            let flags = event.modifierFlags.intersection([.command, .shift, .control, .option])
            guard !event.isARepeat, flags == .command || flags == [.command, .shift],
                  event.charactersIgnoringModifiers?.lowercased() == "v" else { return }
            Task { @MainActor in onPaste() }
        }
    }

    func stop() {
        if let monitor = monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
    }
}

enum QuickKey {
    case paste, escape

    static func match(_ event: CGEvent) -> QuickKey? {
        guard event.type == .keyDown, event.getIntegerValueField(.keyboardEventAutorepeat) == 0 else { return nil }
        let code = event.getIntegerValueField(.keyboardEventKeycode)
        let flags = event.flags.intersection([.maskCommand, .maskShift, .maskAlternate, .maskControl])
        if flags.isEmpty && code == kVK_Escape { return .escape }
        guard flags == .maskCommand || flags == [.maskCommand, .maskShift] else { return nil }
        // Session taps can deliver key codes before AppKit resolves the character.
        let character = NSEvent(cgEvent: event)?.charactersIgnoringModifiers?.lowercased() ?? ""
        return character == "v" || (character.isEmpty && code == kVK_ANSI_V) ? .paste : nil
    }
}

// Unlike the card monitor, prepare the clipboard before the target receives ⌘V.
// The tap runs synchronously on the main run loop only during a Quick Queue.
@MainActor
final class QuickTap {
    private var port: CFMachPort?
    private var handler: ((Bool) -> Bool)?
    var isRunning: Bool {
        guard let port, CFMachPortIsValid(port) else { return false }
        return CGEvent.tapIsEnabled(tap: port)
    }

    func start(_ action: @escaping (Bool) -> Bool) -> Bool {
        stop()
        guard PasteWatcher.trusted,
              let tap = CGEvent.tapCreate(tap: .cgSessionEventTap, place: .headInsertEventTap,
                options: .defaultTap, eventsOfInterest: 1 << CGEventType.keyDown.rawValue,
                callback: { _, type, event, context in
                    let pass = Unmanaged.passUnretained(event)
                    guard let context else { return pass }
                    return MainActor.assumeIsolated {
                        let owner = Unmanaged<QuickTap>.fromOpaque(context).takeUnretainedValue()
                        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
                            if let port = owner.port { CGEvent.tapEnable(tap: port, enable: true) }
                            return pass
                        }
                        guard let key = QuickKey.match(event) else { return pass }
                        return owner.handler?(key == .escape) == true ? nil : pass
                    }
                }, userInfo: Unmanaged.passUnretained(self).toOpaque()),
              let source = CFMachPortCreateRunLoopSource(nil, tap, 0) else { return false }
        handler = action
        port = tap
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)
        guard isRunning else { stop(); return false }
        return true
    }

    func stop() {
        if let port { CFMachPortInvalidate(port) }
        port = nil
        handler = nil
    }

    deinit {
        if let port { CFMachPortInvalidate(port) }
    }
}

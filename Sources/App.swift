import AppKit
import ServiceManagement
import SwiftUI

@main
enum PanoMain {
    @MainActor static let delegate = AppDelegate()

    @MainActor static func main() {
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        app.delegate = delegate
        app.run()
    }
}

/// Öndeki uygulamanın odağını bozmadan klavye alabilen tam ekran panel.
final class OverlayPanel: NSPanel {
    weak var model: AppModel?

    override var canBecomeKey: Bool { true }

    override func sendEvent(_ event: NSEvent) {
        if let model = model {
            if event.type == .scrollWheel, model.draft == nil, model.recording == nil {
                model.scroll(event)
                return
            }
            if event.type == .keyDown {
                if model.handleKey(event) { return }
            }
        }
        super.sendEvent(event)
    }

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        guard let model = model else { return super.performKeyEquivalent(with: event) }
        if event.type == .keyDown, model.handleKey(event) { return true }
        // Uygulamanın Düzen menüsü yok; metin alanlarının kısayollarını elle ilet.
        if (model.draft != nil || model.editingSearch), event.modifierFlags.contains(.command) {
            let shift = event.modifierFlags.contains(.shift)
            var action: Selector?
            switch event.charactersIgnoringModifiers?.lowercased() ?? "" {
            case "x": action = #selector(NSText.cut(_:))
            case "c": action = #selector(NSText.copy(_:))
            case "v": action = #selector(NSText.paste(_:))
            case "a": action = #selector(NSText.selectAll(_:))
            case "z": action = Selector((shift ? "redo:" : "undo:"))
            default: break
            }
            if let action = action, NSApp.sendAction(action, to: nil, from: self) { return true }
        }
        return super.performKeyEquivalent(with: event)
    }

    override func resignKey() {
        super.resignKey()
        Task { @MainActor [weak self] in
            guard let self = self, !self.isKeyWindow else { return }
            self.model?.hide()
        }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let model = AppModel()
    private var overlay: OverlayPanel?
    private var hudPanel: NSPanel?
    private var statusItem: NSStatusItem?

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Şifre yazarken "--" ya da tırnak gibi karakterleri macOS değiştirmesin.
        for key in ["NSAutomaticQuoteSubstitutionEnabled", "NSAutomaticDashSubstitutionEnabled",
                    "NSAutomaticTextReplacementEnabled", "NSAutomaticSpellingCorrectionEnabled",
                    "NSAutomaticCapitalizationEnabled", "NSAutomaticPeriodSubstitutionEnabled"] {
            UserDefaults.standard.set(false, forKey: key)
        }
        model.shell = self
        model.load()
        buildOverlay()
        buildHUD()
        buildStatusItem()

        HotKeyCenter.shared.onFire = { [weak self] slot in
            if slot == .open { self?.model.toggle() } else { self?.model.advance() }
        }
        let key = HotKeySlot.open.saved
        if !HotKeyCenter.shared.register(.open, key) {
            model.notice = "\(key.label) başka bir uygulamada. Menü çubuğundan kısayolu değiştir."
        }
        model.show()
    }

    /// Uygulamaya tekrar çift tıklanınca ekran açılsın.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        model.show()
        return false
    }

    // MARK: Pencereler

    private func buildOverlay() {
        let panel = OverlayPanel(
            contentRect: NSRect(x: 0, y: 0, width: 800, height: 600),
            styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.model = model
        panel.level = .popUpMenu
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        let host = NSHostingView(rootView: RootView(model: model))
        host.sizingOptions = []
        panel.contentView = host
        overlay = panel
    }

    private func buildHUD() {
        let panel = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 386, height: 78),
            styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.level = .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.ignoresMouseEvents = true
        let host = NSHostingView(rootView: QueueHUD(model: model))
        host.sizingOptions = []
        panel.contentView = host
        hudPanel = panel
    }

    private var activeScreen: NSScreen? {
        let mouse = NSEvent.mouseLocation
        return NSScreen.screens.first(where: { $0.frame.contains(mouse) }) ?? NSScreen.main
    }

    func presentOverlay() {
        guard let panel = overlay, let screen = activeScreen else { return }
        panel.setFrame(screen.frame, display: true)
        panel.alphaValue = 0
        panel.makeKeyAndOrderFront(nil)
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.16
            panel.animator().alphaValue = 1
        }
    }

    func dismissOverlay() {
        overlay?.orderOut(nil)
    }

    func refreshHUD() {
        guard let panel = hudPanel else { return }
        guard model.hud != nil, !model.visible, let screen = activeScreen else {
            panel.orderOut(nil)
            return
        }
        let area = screen.visibleFrame
        let size = NSSize(width: 386, height: 78)
        let origin = NSPoint(x: area.midX - size.width / 2, y: area.maxY - size.height - 4)
        panel.setFrame(NSRect(origin: origin, size: size), display: true)
        panel.orderFrontRegardless()
    }

    // MARK: Menü çubuğu

    private func buildStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.button?.image = NSImage(
            systemSymbolName: "square.stack.3d.up.fill", accessibilityDescription: "Pano")
        let menu = NSMenu()
        menu.delegate = self
        item.menu = menu
        statusItem = item
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        add(menu, "Aç  (\(HotKeySlot.open.saved.label))", #selector(openDeck))
        if model.queueActive { add(menu, "Kopyalama sırasını iptal et", #selector(cancelQueue)) }
        menu.addItem(.separator())
        let themes = NSMenu(title: "Tema")
        for theme in Theme.allCases {
            let item = themes.addItem(withTitle: theme.name, action: #selector(selectTheme(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = theme.rawValue
            item.state = model.theme == theme ? .on : .off
        }
        menu.addItem(withTitle: "Tema", action: nil, keyEquivalent: "").submenu = themes
        add(menu, "Kart seçilince otomatik kopyala", #selector(toggleAutoCopy), on: model.autoCopy)
        add(menu, "Mac açılınca başlat", #selector(toggleLogin), on: SMAppService.mainApp.status == .enabled)
        add(menu, "⌘V ile sıradakine geç (Erişilebilirlik izni)", #selector(askPermission),
            on: PasteWatcher.trusted)
        menu.addItem(.separator())
        add(menu, "Açma kısayolunu değiştir…", #selector(recordOpen))
        add(menu, "Sıradaki kısayolunu değiştir…  (\(HotKeySlot.next.saved.label))", #selector(recordNext))
        menu.addItem(.separator())
        add(menu, "Çıkış", #selector(quit))
    }

    private func add(_ menu: NSMenu, _ title: String, _ action: Selector, on: Bool = false) {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
        item.target = self
        item.state = on ? .on : .off
        menu.addItem(item)
    }

    @objc private func openDeck() { model.show() }
    @objc private func selectTheme(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String, let theme = Theme(rawValue: raw) else { return }
        model.theme = theme
    }
    @objc private func cancelQueue() { model.cancelQueue() }
    @objc private func toggleAutoCopy() { model.autoCopy.toggle() }
    @objc private func askPermission() { PasteWatcher.askPermission() }
    @objc private func recordOpen() { model.startRecording(.open) }
    @objc private func recordNext() { model.startRecording(.next) }
    @objc private func quit() { NSApp.terminate(nil) }

    @objc private func toggleLogin() {
        do {
            if SMAppService.mainApp.status == .enabled {
                try SMAppService.mainApp.unregister()
            } else {
                try SMAppService.mainApp.register()
            }
        } catch {
            model.notice = "Başlangıç ayarı değişmedi: \(error.localizedDescription)"
            model.show()
        }
    }
}

import AppKit
import OSLog
import ServiceManagement
import SwiftUI

@main
enum PanoMain {
    @MainActor static let delegate = AppDelegate()

    @MainActor static func main() {
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        // Aynı kimliğe sahip başka bir kopya kısayolları ve panoyu paylaşmasın.
        if let id = Bundle.main.bundleIdentifier,
           let other = NSRunningApplication.runningApplications(withBundleIdentifier: id).first(where: {
               !$0.isTerminated && $0.processIdentifier != ProcessInfo.processInfo.processIdentifier
           }) {
            let ui = AppLanguage(rawValue: UserDefaults.standard.string(forKey: "language") ?? "")?.resolved() ?? AppLanguage.system.resolved()
            let alert = NSAlert()
            alert.messageText = ui("Pano zaten çalışıyor", "Pano is already running")
            let path = other.bundleURL?.path ?? "Pano"
            alert.informativeText = ui("Açık kopya: \(path)\nBu sürümü açmak için önce menü çubuğundan çalışan Pano’dan çık.",
                                       "Running copy: \(path)\nQuit Pano from the menu bar before opening this version.")
            alert.runModal()
            return
        }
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
            if event.type == .scrollWheel, !model.quickTab, model.draft == nil, model.recording == nil {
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
        if model.settingsOpen { return super.performKeyEquivalent(with: event) }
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
    private var ui: AppLanguage { model.ui }
    private var overlay: OverlayPanel?
    private var hudPanel: QueuePanel?
    private var statusItem: NSStatusItem?

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Şifre yazarken "--" ya da tırnak gibi karakterleri macOS değiştirmesin.
        for key in ["NSAutomaticQuoteSubstitutionEnabled", "NSAutomaticDashSubstitutionEnabled",
                    "NSAutomaticTextReplacementEnabled", "NSAutomaticSpellingCorrectionEnabled",
                    "NSAutomaticCapitalizationEnabled", "NSAutomaticPeriodSubstitutionEnabled"] {
            UserDefaults.standard.set(false, forKey: key)
        }
        Logger(subsystem: "com.pano.app", category: "Permissions")
            .notice("Accessibility trusted: \(PasteWatcher.trusted, privacy: .public)")
        model.shell = self
        model.load()
        buildOverlay()
        buildHUD()
        buildStatusItem()
        Maintenance.shared.start()

        HotKeyCenter.shared.onFire = { [weak self] slot in
            switch slot {
            case .open: self?.model.toggle()
            case .quick: self?.model.quickShortcut()
            case .next: self?.model.advance()
            }
        }
        for slot in [HotKeySlot.open, .quick] {
            let key = slot.saved
            guard !HotKeyCenter.shared.register(slot, key) else { continue }
            model.notify(.warning, ui("\(key.label) başka bir uygulamada. Menü çubuğundan kısayolu değiştir.", "\(key.label) is in use. Change the shortcut in the menu bar."))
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
        let panel = QueuePanel(
            contentRect: NSRect(origin: .zero, size: QueuePanel.headerSize),
            styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.level = .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.ignoresMouseEvents = true
        panel.togglePreview = { [weak self] in self?.togglePreview() }
        panel.savePosition = { [weak self] position in self?.model.queuePosition = position }
        panel.reposition = { [weak self] in self?.refreshHUD() }
        let host = NSHostingView(rootView: QueueHUD(model: model, togglePreview: panel.togglePreview))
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

    private func togglePreview() {
        guard model.collecting else { return }
        model.previewEdge = model.previewEdge == nil ? .bottom : nil
        refreshHUD()
    }

    func refreshHUD() {
        guard let panel = hudPanel else { return }
        if !model.collecting || model.visible {
            model.previewEdge = nil
            panel.cancelDrag()
        }
        guard model.hud != nil, !model.visible, let screen = activeScreen else {
            panel.orderOut(nil)
            return
        }
        panel.ignoresMouseEvents = !model.collecting
        panel.place(model: model, fallback: screen)
        panel.orderFrontRegardless()
    }

    // MARK: Menü çubuğu

    private func buildStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        // Şablon simgenin rengini macOS menü çubuğuna göre ayarlar.
        let logo = NSImage(size: NSSize(width: 18, height: 18), flipped: false) { _ in
            NSColor.black.setFill()
            NSGraphicsContext.saveGraphicsState()
            let tilt = NSAffineTransform()
            tilt.translateX(by: 7, yBy: 9)
            tilt.rotate(byDegrees: 16)
            tilt.concat()
            NSBezierPath(roundedRect: NSRect(x: -5, y: -7, width: 10, height: 14),
                         xRadius: 2, yRadius: 2).fill()
            NSGraphicsContext.restoreGraphicsState()

            let card = NSBezierPath(roundedRect: NSRect(x: 5, y: 1, width: 12, height: 15),
                                    xRadius: 2, yRadius: 2)
            NSGraphicsContext.current?.compositingOperation = .clear
            card.lineWidth = 2
            card.stroke()
            NSGraphicsContext.current?.compositingOperation = .sourceOver
            card.fill()
            let letter = NSAttributedString(string: "P", attributes: [
                .font: NSFont.systemFont(ofSize: 12, weight: .heavy)
            ])
            NSGraphicsContext.current?.compositingOperation = .destinationOut
            letter.draw(at: NSPoint(x: 11 - letter.size().width / 2, y: 8.5 - letter.size().height / 2))
            NSGraphicsContext.current?.compositingOperation = .sourceOver
            return true
        }
        logo.isTemplate = true
        logo.accessibilityDescription = "Pano"
        item.button?.image = logo
        let menu = NSMenu()
        menu.delegate = self
        item.menu = menu
        statusItem = item
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        add(menu, ui("Aç  (\(HotKeySlot.open.saved.label))", "Open  (\(HotKeySlot.open.saved.label))"), #selector(openDeck))
        add(menu, ui("Hızlı Sıra", "Quick Queue") + "  (" + HotKeySlot.quick.saved.label + ")", #selector(quick))
        if model.queueActive { add(menu, ui("Kopyalama sırasını iptal et", "Cancel copy sequence"), #selector(cancelQueue)) }
        menu.addItem(.separator())
        add(menu, ui("Ayarlar…", "Settings…"), #selector(openSettings))
        add(menu, ui("Mac açılınca başlat", "Open at login"), #selector(toggleLogin), on: SMAppService.mainApp.status == .enabled)
        add(menu, ui("İzinler…", "Permissions…"), #selector(openPermissions))
        menu.addItem(.separator())
        add(menu, ui("Açma kısayolunu değiştir…", "Change open shortcut…"), #selector(recordOpen))
        add(menu, ui("Hızlı Sıra kısayolunu değiştir…", "Change Quick Queue shortcut…") + "  (" + HotKeySlot.quick.saved.label + ")", #selector(recordQuick))
        add(menu, ui("Sıradaki kısayolunu değiştir…  (\(HotKeySlot.next.saved.label))", "Change next step shortcut…  (\(HotKeySlot.next.saved.label))"), #selector(recordNext))
        menu.addItem(.separator())
        let updates = Maintenance.shared.available.map { ui("Pano \($0) hazır…", "Pano \($0) available…") }
        add(menu, updates ?? ui("Güncellemeler ve kaldırma…", "Updates and uninstall…"), #selector(openMaintenance))
        add(menu, ui("Çıkış", "Quit"), #selector(quit))
    }

    private func add(_ menu: NSMenu, _ title: String, _ action: Selector, on: Bool = false) {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
        item.target = self
        item.state = on ? .on : .off
        menu.addItem(item)
    }

    @objc private func openDeck() { model.show() }
    @objc private func openSettings() { model.openSettings() }
    @objc private func quick() { model.quickShortcut() }
    @objc private func recordQuick() { model.startRecording(.quick) }
    @objc private func cancelQueue() { model.cancelQueue() }
    @objc private func openPermissions() { model.openSettings(.permissions) }
    @objc private func recordOpen() { model.startRecording(.open) }
    @objc private func recordNext() { model.startRecording(.next) }
    @objc private func openMaintenance() { model.openSettings(.maintenance) }
    @objc private func quit() { NSApp.terminate(nil) }

    @objc private func toggleLogin() {
        do {
            if SMAppService.mainApp.status == .enabled {
                try SMAppService.mainApp.unregister()
            } else {
                try SMAppService.mainApp.register()
            }
        } catch {
            model.notify(.error, ui("Başlangıç ayarı değişmedi: \(error.localizedDescription)", "Could not change login setting: \(error.localizedDescription)"))
            model.show()
        }
    }
}

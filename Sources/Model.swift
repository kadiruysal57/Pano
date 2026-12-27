import AppKit
import Combine
import SwiftUI

enum Theme: String, CaseIterable {
    case jarvis, minimal, amber

    var defaultTransparency: Double { self == .jarvis ? 45 : 17 }

    func name(_ ui: AppLanguage) -> String {
        switch self {
        case .jarvis: return "Jarvis"
        case .minimal: return "Minimal"
        case .amber: return ui("Kehribar", "Amber")
        }
    }
}

struct QuickSession {
    var changeCount: Int
    var automatic = false
    var steps: [Step] = []
    var pasted = 0
    var deadline = Date().addingTimeInterval(300)
}

struct CopyQueue {
    let id = UUID()
    var steps: [Step]
    var index: Int
    var changeCount: Int
}

struct AppNotice: Identifiable {
    enum Kind { case success, warning, error }
    let id = UUID()
    let kind: Kind
    let message: String
}

struct HUDState: Equatable {
    var index: Int
    var count: Int
    var hint: String
}

@MainActor
final class AppModel: ObservableObject {
    @Published var clips: [Clip] = []
    @Published var position: CGFloat = 0
    @Published var query = ""
    @Published var editingSearch = false
    let editorTab = PassthroughSubject<Bool, Never>()
    @Published var draft: Clip?
    @Published var confirmDelete = false
    @Published var visible = false
    @Published var copiedID: UUID?
    @Published var recording: HotKeySlot?
    @Published private var notices: [AppNotice] = []
    private var noticeTask: Task<Void, Never>?
    var notice: AppNotice? { notices.first }
    @Published var hud: HUDState?
    @Published var previewEdge: Edge?
    private static let positionKey = "quickQueueHUDPosition"
    @Published var queuePosition: QueuePanel.Position? = UserDefaults.standard.data(forKey: AppModel.positionKey)
        .flatMap { try? JSONDecoder().decode(QueuePanel.Position.self, from: $0) } {
        didSet {
            let data = queuePosition.flatMap { try? JSONEncoder().encode($0) }
            UserDefaults.standard.set(data, forKey: Self.positionKey)
        }
    }

    func resetQueuePosition() {
        queuePosition = nil
        shell?.refreshHUD()
    }

    @Published private(set) var deleted: (clip: Clip, index: Int)?

    weak var shell: AppDelegate?

    private var queue: CopyQueue?
    private var canSave = true
    private let watcher = PasteWatcher()
    private var settleTask: Task<Void, Never>?
    private var navigationOrigin: UUID?
    private var undoTask: Task<Void, Never>?
    private var queueTask: Task<Void, Never>?
    private var nextShortcutAvailable = false
    private var advanceTask: Task<Void, Never>?
    private var expiryTask: Task<Void, Never>?
    private var hudTask: Task<Void, Never>?

    enum SettingsTab: CaseIterable { case general, permissions, maintenance }
    @Published var settingsTab = SettingsTab.general
    @Published var settingsOpen = false
    @Published var language = AppLanguage(rawValue: UserDefaults.standard.object(forKey: "language") as? String ?? "") ?? .system {
        didSet {
            UserDefaults.standard.set(language.rawValue, forKey: "language")
            if let queue { showStep(queue) }
            if quick != nil { updateQuickHUD() }
        }
    }

    var ui: AppLanguage { language.resolved() }

    @Published var theme = Theme(rawValue: UserDefaults.standard.object(forKey: "theme") as? String ?? "") ?? .jarvis {
        didSet { UserDefaults.standard.set(theme.rawValue, forKey: "theme") }
    }

    @Published private var transparencyByTheme =
        UserDefaults.standard.object(forKey: "backgroundTransparency") as? [String: Double] ?? [:]

    var backgroundTransparency: Double {
        get {
            let value = transparencyByTheme[theme.rawValue] ?? theme.defaultTransparency
            return value.isFinite ? min(100, max(0, value)) : theme.defaultTransparency
        }
        set {
            guard newValue.isFinite else { return }
            transparencyByTheme[theme.rawValue] = min(100, max(0, newValue.rounded()))
            UserDefaults.standard.set(transparencyByTheme, forKey: "backgroundTransparency")
        }
    }

    @Published var showStepIndicator = UserDefaults.standard.object(forKey: "showStepIndicator") as? Bool ?? true {
        didSet {
            UserDefaults.standard.set(showStepIndicator, forKey: "showStepIndicator")
            if !showStepIndicator && quick == nil { setHUD(nil) }
        }
    }

    @Published var autoCopy = UserDefaults.standard.object(forKey: "autoCopy") as? Bool ?? true {
        didSet {
            UserDefaults.standard.set(autoCopy, forKey: "autoCopy")
            if !autoCopy { navigationOrigin = nil }
        }
    }

    var filtered: [Clip] {
        if query.isEmpty { return clips }
        return clips.filter { clip in
            if clip.title.localizedCaseInsensitiveContains(query) { return true }
            return clip.steps.contains { step in
                step.label.localizedCaseInsensitiveContains(query)
                    || (!step.secret && step.value.localizedCaseInsensitiveContains(query))
            }
        }
    }

    var focusIndex: Int {
        let last = max(filtered.count - 1, 0)
        return min(max(Int(position.rounded()), 0), last)
    }

    var focused: Clip? {
        let list = filtered
        return list.indices.contains(focusIndex) ? list[focusIndex] : nil
    }

    var queueActive: Bool { queue != nil || quick != nil }

    // MARK: Bildirimler

    func notify(_ kind: AppNotice.Kind, _ message: String) {
        clearTemporaryNotices()
        let item = AppNotice(kind: kind, message: message)
        if kind == .error {
            if !notices.contains(where: { $0.message == message }) { notices.append(item) }
            return
        }
        // Do not cover a pending error with a shortcut confirmation.
        guard notices.isEmpty else { return }
        notices.append(item)
        guard kind == .success else { return }
        noticeTask = Task { @MainActor [weak self] in
            await AppModel.wait(3)
            guard !Task.isCancelled, let self, self.notice?.id == item.id else { return }
            self.dismissNotice()
        }
    }

    func dismissNotice() {
        noticeTask?.cancel()
        if !notices.isEmpty { notices.removeFirst() }
    }

    private func clearTemporaryNotices() {
        noticeTask?.cancel()
        notices.removeAll { $0.kind != .error }
    }

    // MARK: Yükleme ve kayıt

    func load() {
        switch Vault.load(ui) {
        case .ok(let saved):
            clips = saved
        case .empty:
            clips = [Clip(title: ui("Örnek sunucu", "Example server"), steps: [
                Step(label: "Host", value: "192.0.2.10"),
                Step(label: ui("Kullanıcı", "Username"), value: "root"),
                Step(label: ui("Şifre", "Password"), value: "ornek-sifre", secret: true),
            ])]
        case .failed(let reason):
            // Var olan kayıt okunamadıysa üstüne asla yazma.
            canSave = false
            notify(.error, ui("Anahtar Zinciri açılamadı, değişiklikler kaydedilmeyecek: \(reason)", "Cannot access Keychain. Changes will not be saved. \(reason)"))
        }
    }

    private func persist() {
        guard canSave else { return }
        if let error = Vault.save(clips, ui) {
            notify(.error, ui("Kaydedilemedi: \(error)", "Could not save: \(error)"))
        }
    }

    // MARK: Aç / kapat

    func openSettings(_ tab: SettingsTab = .general) {
        settingsTab = tab
        show()
        stopNavigation()
        editingSearch = false
        confirmDelete = false
        recording = nil
        settingsOpen = true
    }

    func toggle() {
        if visible { hide() } else { show() }
    }

    func show() {
        guard !visible else { return }
        captureQuick()
        query = ""
        confirmDelete = false
        copiedID = nil
        position = CGFloat(focusIndex)
        visible = true
        shell?.presentOverlay()
        shell?.refreshHUD()
    }

    func hide() {
        guard visible else { return }
        clearTemporaryNotices()
        stopNavigation()
        editingSearch = false
        clearUndo()
        settingsOpen = false
        recording = nil
        confirmDelete = false
        // Taslak bilerek durur: başka uygulamadan metin alıp dönebilirsin.
        // Arama silinirken seçili kart aynı kalsın.
        let current = focused?.id
        query = ""
        if let current = current, let i = clips.firstIndex(where: { $0.id == current }) {
            position = CGFloat(i)
        }
        visible = false
        shell?.dismissOverlay()
        shell?.refreshHUD()
    }

    // MARK: Kaydırma

    func scroll(_ event: NSEvent) {
        guard !settingsOpen else { return }
        let count = filtered.count
        guard count > 1 else { return }
        let dx = event.scrollingDeltaX
        let dy = event.scrollingDeltaY
        let delta = abs(dx) >= abs(dy) ? dx : dy
        guard delta != 0 else { return }

        if !event.hasPreciseScrollingDeltas {
            move(delta < 0 ? 1 : -1)
            return
        }
        let before = focusIndex
        beginNavigation()
        let upper = CGFloat(count - 1) + 0.3
        position = min(max(position - delta / 180, -0.3), upper)
        focusChanged(from: before)
        scheduleSettle(after: 0.14)
    }

    func move(_ step: Int) {
        let count = filtered.count
        guard count > 0 else { return }
        go(to: min(max(focusIndex + step, 0), count - 1))
    }

    func go(to index: Int) {
        let before = focusIndex
        guard before != index || position != CGFloat(index) else { return }
        beginNavigation()
        withAnimation(slide) {
            position = CGFloat(index)
        }
        focusChanged(from: before)
        scheduleSettle(after: 0.1)
    }

    private var slide: Animation? {
        NSWorkspace.shared.accessibilityDisplayShouldReduceMotion ? nil : .spring(response: 0.34, dampingFraction: 0.86)
    }

    // Yalnızca gerçekten farklı bir karta geçildiğinde otomatik kopyala.
    private func beginNavigation() {
        if autoCopy && !confirmDelete && navigationOrigin == nil { navigationOrigin = focused?.id }
    }

    private func stopNavigation() {
        settleTask?.cancel()
        navigationOrigin = nil
        position = CGFloat(focusIndex)
    }

    private func focusChanged(from before: Int) {
        guard before != focusIndex else { return }
        copiedID = nil
        NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
    }

    private func scheduleSettle(after delay: Double) {
        settleTask?.cancel()
        settleTask = Task { @MainActor [weak self] in
            await AppModel.wait(delay)
            guard let self = self, !Task.isCancelled else { return }
            withAnimation(self.slide) {
                self.position = CGFloat(self.focusIndex)
            }
            await AppModel.wait(0.22)
            guard !Task.isCancelled else { return }
            defer { self.navigationOrigin = nil }
            guard self.quick == nil, !self.quickTab, let origin = self.navigationOrigin, self.visible, self.autoCopy,
                  !self.confirmDelete, self.draft == nil, self.recording == nil,
                  let clip = self.focused, clip.id != origin else { return }
            self.copy(clip)
        }
    }

    // MARK: Hızlı Sıra

    @Published var quickTab = false
    @Published private(set) var quick: QuickSession?
    private let quickTap = QuickTap()
    private var requestedQuickAccess = false
    private var quickTask: Task<Void, Never>?

    var collecting: Bool { quick?.pasted == 0 }

    func selectQuick(_ selected: Bool) {
        stopNavigation()
        editingSearch = false
        confirmDelete = false
        copiedID = nil
        quickTab = selected
    }

    func quickShortcut() {
        guard draft == nil, recording == nil else { show(); return }
        if quick != nil {
            selectQuick(true)
            show()
        } else {
            beginQuick()
        }
    }

    func beginQuick() {
        guard quick == nil else { return }
        endQueue()
        selectQuick(true)
        quick = QuickSession(changeCount: Clipboard.changeCount)
        hide()
        if !PasteWatcher.trusted && !requestedQuickAccess {
            requestedQuickAccess = true
            PasteWatcher.requestAccess()
        }
        refreshQuickTap()
        updateQuickHUD()
        quickTask = Task { @MainActor [weak self] in
            var nextCheck = Date().addingTimeInterval(0.6)
            while !Task.isCancelled {
                await AppModel.wait(0.06)
                guard !Task.isCancelled, let self, let session = self.quick else { return }
                if Date() >= session.deadline {
                    self.cancelQueue()
                    return
                }
                self.captureQuick()
                if Date() >= nextCheck {
                    self.refreshQuickTap()
                    nextCheck = Date().addingTimeInterval(0.6)
                }
            }
        }
    }

    private func refreshQuickTap() {
        guard let session = quick else { return }
        let trusted = PasteWatcher.trusted
        if trusted && session.automatic && quickTap.isRunning { return }
        if !trusted && !session.automatic { return }
        quickTap.stop()
        let automatic = trusted && quickTap.start { [weak self] escape in
            guard let self, !self.visible, self.quick != nil else { return false }
            if escape { self.cancelQueue(); return true }
            self.quickPaste()
            return false
        }
        if automatic != session.automatic {
            quick?.automatic = automatic
            updateQuickHUD()
        }
    }

    func captureQuick() {
        guard let session = quick else { return }
        let count = Clipboard.changeCount
        guard count != session.changeCount else { return }
        guard collecting else { cancelQueue(); return }
        // Skip concealed and non-text changes without reading the same data on every poll.
        guard !Clipboard.concealed, let text = Clipboard.text, !text.isEmpty else {
            quick?.changeCount = count
            return
        }
        guard Clipboard.changeCount == count else { return }
        quick?.changeCount = count
        appendQuick([Step(value: text, secret: Parser.looksSecret(label: "", value: text))])
    }

    private func appendQuick(_ steps: [Step]) {
        guard collecting else { return }
        quick?.steps += steps.filter { !$0.value.isEmpty }.map {
            Step(label: $0.label, value: $0.value, secret: $0.secret)
        }
        quick?.deadline = Date().addingTimeInterval(300)
        updateQuickHUD()
    }

    func removeQuick(_ id: UUID) {
        guard collecting else { return }
        quick?.steps.removeAll { $0.id == id }
        updateQuickHUD()
    }

    func moveQuick(_ offsets: IndexSet, to destination: Int) {
        guard collecting, let count = quick?.steps.count, !offsets.isEmpty,
              offsets.allSatisfy({ $0 < count }), (0...count).contains(destination) else { return }
        quick?.steps.move(fromOffsets: offsets, toOffset: destination)
        quick?.deadline = Date().addingTimeInterval(300)
    }

    func saveQuick() {
        guard collecting, let steps = quick?.steps, !steps.isEmpty else { return }
        draft = Clip(steps: steps)
    }

    // Manual preparation also supports context-menu paste and untrusted installations.
    func prepareQuick() {
        captureQuick()
        guard let steps = quick?.steps, !steps.isEmpty else { return }
        cancelQueue()
        startQueue(CopyQueue(steps: steps, index: 0, changeCount: 0))
        hide()
    }

    private func quickPaste() {
        captureQuick()
        guard var session = quick, let step = session.steps.first else { return }
        session.changeCount = Clipboard.write(step)
        scheduleExpiry(changeCount: session.changeCount, secret: step.secret)
        session.steps.removeFirst()
        session.pasted += 1
        session.deadline = Date().addingTimeInterval(300)
        if session.steps.isEmpty {
            cancelQueue()
            if showStepIndicator {
                setHUD(HUDState(index: 0, count: 0, hint: ui("Sıra tamamlandı", "Queue complete")))
            }
        } else {
            quick = session
            updateQuickHUD()
        }
    }

    private func updateQuickHUD() {
        guard let session = quick else { return }
        let n = session.steps.count
        let hint: String
        if !session.automatic {
            hint = PasteWatcher.trusted
                ? ui("\(n) öğe · ⌘V yeniden bağlanıyor", "\(n) items · Reconnecting ⌘V")
                : ui("\(n) öğe · ⌘V için Erişilebilirlik izni ver", "\(n) items · Allow Accessibility for ⌘V")
        } else if session.pasted > 0 {
            hint = ui("Hızlı Sıra · \(n) kaldı · ⌘V", "Quick Queue · \(n) left · ⌘V")
        } else {
            hint = ui("Toplanıyor · \(n) öğe · ⌘V", "Collecting · \(n) \(n == 1 ? "item" : "items") · ⌘V")
        }
        setHUD(HUDState(index: 0, count: 0, hint: hint))
    }

    // MARK: Kopyalama ve sıra

    func copyAndClose(_ clip: Clip) {
        if collecting {
            captureQuick()
            appendQuick(clip.steps)
        } else {
            if quick != nil { cancelQueue() }
            copy(clip)
        }
        hide()
    }

    func copyOnly(_ step: Step, of clip: Clip) {
        guard !confirmDelete else { return }
        if collecting {
            captureQuick()
            appendQuick([step])
            hide()
            return
        }
        if quick != nil { cancelQueue() }
        startQueue(CopyQueue(steps: [step], index: 0, changeCount: 0))
        hide()
    }

    private func copy(_ clip: Clip) {
        let steps = clip.steps.filter { !$0.value.isEmpty }
        guard !steps.isEmpty else { return }
        startQueue(CopyQueue(steps: steps, index: 0, changeCount: 0))
        withAnimation(.easeOut(duration: 0.2)) { copiedID = clip.id }
    }

    private func startQueue(_ new: CopyQueue) {
        endQueue()
        queue = new
        if new.steps.count > 1 {
            nextShortcutAvailable = HotKeyCenter.shared.register(.next, HotKeySlot.next.saved)
            refreshPasteWatcher(for: new.id)
            // İzin sonradan verilirse mevcut adımı tekrar kopyalamadan izlemeye başla.
            queueTask = Task { @MainActor [weak self] in
                while !Task.isCancelled {
                    await AppModel.wait(0.6)
                    guard !Task.isCancelled, let self, let current = self.queue else { return }
                    guard Clipboard.changeCount == current.changeCount else {
                        self.cancelQueue()
                        return
                    }
                    let wasRunning = self.watcher.isRunning
                    let wasUnavailable = self.monitorUnavailable
                    self.refreshPasteWatcher(for: current.id)
                    if wasRunning != self.watcher.isRunning || wasUnavailable != self.monitorUnavailable {
                        self.showStep(current)
                    }
                }
            }
        }
        loadCurrentStep()
    }

    private var monitorUnavailable = false

    private func refreshPasteWatcher(for id: UUID) {
        monitorUnavailable = false
        guard PasteWatcher.trusted else {
            if watcher.isRunning { watcher.stop() }
            return
        }
        guard !watcher.isRunning else { return }
        watcher.start { [weak self] in
            guard let self, self.queue?.id == id else { return }
            self.pasted()
        }
        monitorUnavailable = !watcher.isRunning
    }

    private func loadCurrentStep() {
        guard var current = queue else { return }
        let step = current.steps[current.index]
        current.changeCount = Clipboard.write(step)
        queue = current
        showStep(current)
        scheduleExpiry(changeCount: current.changeCount, secret: step.secret)
        if current.index == current.steps.count - 1 {
            endQueue()
        }
    }

    private func showStep(_ current: CopyQueue) {
        guard showStepIndicator else { return }
        let count = current.steps.count
        let hint: String
        if current.index == count - 1 {
            hint = count > 1 ? ui("Son adım hazır", "Last step ready") : ui("Kopyalandı", "Copied")
        } else if watcher.isRunning {
            hint = ui("⌘V ile yapıştır", "Paste with ⌘V")
        } else {
            let reason = monitorUnavailable
                ? ui("Otomatik geçiş başlamadı", "Auto-advance unavailable")
                : ui("Ayarlar → İzinler", "Settings → Permissions")
            hint = nextShortcutAvailable
                ? ui("Sonraki için \(HotKeySlot.next.saved.label) · \(reason)", "Next: \(HotKeySlot.next.saved.label) · \(reason)")
                : reason
        }
        setHUD(HUDState(index: current.index, count: count, hint: hint))
    }

    private func pasted() {
        guard let current = queue, advanceTask == nil else { return }
        guard Clipboard.changeCount == current.changeCount else {
            // Araya başka bir kopyalama girmiş; onun üstüne yazma.
            cancelQueue()
            return
        }
        advanceTask = Task { @MainActor [weak self] in
            // Hedef uygulama panoyu okusun diye kısa bekleme.
            await AppModel.wait(0.16)
            guard let self = self, !Task.isCancelled else { return }
            self.advanceTask = nil
            self.advance()
        }
    }

    func advance() {
        advanceTask?.cancel()
        advanceTask = nil
        guard var current = queue, current.index + 1 < current.steps.count else { return }
        // Bekleme sırasında başka bir uygulama panoyu değiştirmiş olabilir.
        guard Clipboard.changeCount == current.changeCount else {
            cancelQueue()
            return
        }
        current.index += 1
        queue = current
        loadCurrentStep()
    }

    func cancelQueue() {
        if quick != nil {
            quickTask?.cancel()
            quickTap.stop()
            quick = nil
            if !visible { quickTab = false }
        }
        endQueue()
        setHUD(nil)
    }

    private func endQueue() {
        queueTask?.cancel()
        queueTask = nil
        advanceTask?.cancel()
        advanceTask = nil
        watcher.stop()
        HotKeyCenter.shared.unregister(.next)
        queue = nil
    }

    /// Gizli değer 90 saniye sonra panodan silinir; bekleyen sıra da kapanır.
    private func scheduleExpiry(changeCount: Int, secret: Bool) {
        expiryTask?.cancel()
        expiryTask = Task { @MainActor [weak self] in
            await AppModel.wait(secret ? 90 : 300)
            guard let self = self, !Task.isCancelled else { return }
            if secret, Clipboard.changeCount == changeCount { Clipboard.clear() }
            if self.queue != nil { self.cancelQueue() }
        }
    }

    private func setHUD(_ state: HUDState?) {
        hudTask?.cancel()
        hud = state
        shell?.refreshHUD()
        guard state != nil, quick == nil else { return }
        hudTask = Task { @MainActor [weak self] in
            await AppModel.wait(3)
            guard let self = self, !Task.isCancelled else { return }
            self.setHUD(nil)
        }
    }

    // MARK: Ekle / düzenle / sil / sırala

    func newClip(fromClipboard: Bool) {
        stopNavigation()
        editingSearch = false
        confirmDelete = false
        var clip = Clip()
        if fromClipboard, let text = Clipboard.text, !text.isEmpty {
            clip.steps = Parser.smart(text)
            if Clipboard.concealed {
                for i in clip.steps.indices { clip.steps[i].secret = true }
            }
        }
        draft = clip
    }

    func edit() {
        stopNavigation()
        editingSearch = false
        confirmDelete = false
        draft = focused
    }

    func cancelEdit() {
        draft = nil
        clearTemporaryNotices()
    }

    func saveDraft() {
        guard var clip = draft else { return }
        clip.steps = clip.steps.compactMap { step in
            var step = step
            // Tek satırlık değerde kazara kalan satır sonunu at; SSH key gibi çok satırlıya dokunma.
            let trimmed = step.value.trimmingCharacters(in: .newlines)
            if !trimmed.contains("\n") { step.value = trimmed }
            step.label = step.label.trimmingCharacters(in: .whitespacesAndNewlines)
            return step.value.isEmpty ? nil : step
        }
        guard !clip.steps.isEmpty else {
            notify(.warning, ui("En az bir adımın değeri dolu olmalı", "Enter a value for at least one step"))
            return
        }
        clip.title = clip.title.trimmingCharacters(in: .whitespacesAndNewlines)
        if clip.title.isEmpty {
            let label = clip.steps[0].label
            clip.title = label.isEmpty ? ui("Adsız kart", "Untitled card") : label
        }
        query = ""
        if let i = clips.firstIndex(where: { $0.id == clip.id }) {
            clips[i] = clip
            position = CGFloat(i)
        } else {
            clips.append(clip)
            position = CGFloat(clips.count - 1)
        }
        draft = nil
        copiedID = nil
        clearTemporaryNotices()
        persist()
    }

    func tapCard(_ clip: Clip) {
        guard let index = filtered.firstIndex(where: { $0.id == clip.id }) else { return }
        if confirmDelete {
            deleteCard(clip)
        } else if index == focusIndex {
            copyAndClose(clip)
        } else {
            go(to: index)
        }
    }

    func requestDelete() {
        guard let clip = focused else { return }
        stopNavigation()
        editingSearch = false
        guard confirmDelete else {
            confirmDelete = true
            return
        }
        deleteCard(clip)
    }

    private func deleteCard(_ clip: Clip) {
        guard let index = clips.firstIndex(where: { $0.id == clip.id }) else { return }
        stopNavigation()
        clearUndo()
        deleted = (clip, index)
        undoTask = Task { @MainActor [weak self] in
            await AppModel.wait(8)
            if !Task.isCancelled { self?.clearUndo() }
        }
        confirmDelete = false
        let current = focused?.id
        if copiedID == clip.id { copiedID = nil }
        withAnimation(slide) {
            clips.remove(at: index)
            position = CGFloat(filtered.firstIndex { $0.id == current } ?? focusIndex)
        }
        persist()
    }

    private func clearUndo() {
        undoTask?.cancel()
        deleted = nil
    }

    func undoDelete() {
        guard let deleted = deleted else { return }
        clearUndo()
        stopNavigation()
        confirmDelete = false
        withAnimation(slide) {
            clips.insert(deleted.clip, at: min(deleted.index, clips.count))
            if !filtered.contains(where: { $0.id == deleted.clip.id }) { query = "" }
            position = CGFloat(filtered.firstIndex { $0.id == deleted.clip.id } ?? 0)
        }
        persist()
    }

    func reorder(_ step: Int) {
        guard query.isEmpty, !confirmDelete else { return }
        let from = focusIndex
        let to = from + step
        guard clips.indices.contains(from), clips.indices.contains(to) else { return }
        stopNavigation()
        withAnimation(slide) {
            clips.swapAt(from, to)
            position = CGFloat(to)
        }
        persist()
    }

    /// Düzenleyici kartı silinen bir adıma erişirse çökmesin diye kimlikle bağlanır.
    func binding(for id: UUID) -> Binding<Step> {
        Binding(
            get: { self.draft?.steps.first(where: { $0.id == id }) ?? Step() },
            set: { value in
                if let i = self.draft?.steps.firstIndex(where: { $0.id == id }) {
                    self.draft?.steps[i] = value
                }
            })
    }

    func splitStep(_ id: UUID) {
        guard let i = draft?.steps.firstIndex(where: { $0.id == id }),
              let step = draft?.steps[i] else { return }
        var parts = Parser.split(step.value)
        if step.secret {
            for j in parts.indices { parts[j].secret = true }
        }
        draft?.steps.replaceSubrange(i...i, with: parts)
    }

    // MARK: Klavye (true: tuş burada tüketildi)

    func handleKey(_ event: NSEvent) -> Bool {
        if let slot = recording { return record(event, slot) }

        let flags = event.modifierFlags
        let cmd = flags.contains(.command)
        let code = event.keyCode

        let settingsShortcut = cmd && event.charactersIgnoringModifiers == ","
        if settingsOpen {
            if code == 53 || settingsShortcut { settingsOpen = false; return true }
            // Ayarlar açıkken kartlara veya taslağa komut gönderme.
            return ![48, 49, 123, 124, 125, 126].contains(code)
        }
        if settingsShortcut { openSettings(); return true }

        if draft != nil {
            if code == 48 && flags.intersection([.command, .option, .control]).isEmpty {
                editorTab.send(flags.contains(.shift))
                return true
            }
            if code == 53 { cancelEdit(); return true }
            if cmd && (code == 36 || code == 76) { saveDraft(); return true }
            return false
        }

        if quickTab {
            if code == 53 {
                if quick != nil { cancelQueue() }
                hide()
                return true
            }
            if code == 36 || code == 76 {
                if !event.isARepeat {
                    if quick == nil { beginQuick() }
                    else { hide() }
                }
                return true
            }
            return false
        }
        let key = event.charactersIgnoringModifiers?.lowercased() ?? ""
        if cmd && key == "f" {
            beginSearch()
            return true
        }
        if editingSearch && ![53, 36, 76, 125, 126].contains(code) {
            if !cmd || !["n", "e"].contains(key) { return false }
        }
        switch code {
        case 53:
            if confirmDelete { confirmDelete = false }
            else if editingSearch { editingSearch = false; setQuery("") }
            else if !query.isEmpty { setQuery("") }
            else { hide() }
            return true
        case 123, 126:
            if cmd { reorder(-1) } else { move(-1) }
            return true
        case 124, 125:
            if cmd { reorder(1) } else { move(1) }
            return true
        case 36, 76:
            guard !event.isARepeat else { return true }
            if confirmDelete { requestDelete() }
            else if let clip = focused { copyAndClose(clip) }
            return true
        case 51:
            if cmd { if !event.isARepeat { requestDelete() } }
            else if !query.isEmpty { setQuery(String(query.dropLast())) }
            return true
        default:
            break
        }

        if cmd {
            switch key {
            case "z" where deleted != nil: undoDelete(); return true
            case "n": newClip(fromClipboard: false); return true
            case "v" where quick == nil: newClip(fromClipboard: true); return true
            case "e": edit(); return true
            default: break
            }
            if let digit = Int(key), digit > 0, let clip = focused, digit <= clip.steps.count {
                copyOnly(clip.steps[digit - 1], of: clip)
                return true
            }
            return false
        }

        // Harf yazınca arama başlar.
        guard !flags.contains(.control), let text = event.characters, !text.isEmpty else { return false }
        let printable = text.unicodeScalars.allSatisfy { scalar in
            scalar.value >= 0x20 && scalar.value != 0x7F && !(0xF700...0xF8FF).contains(scalar.value)
        }
        guard printable else { return false }
        if query.isEmpty && text == " " { return true }
        setQuery(query + text)
        return true
    }

    func beginSearch() {
        stopNavigation()
        confirmDelete = false
        editingSearch = true
    }

    func setQuery(_ text: String) {
        guard query != text else { return }
        stopNavigation()
        confirmDelete = false
        copiedID = nil
        query = text
        position = 0
    }

    // MARK: Kısayol değiştirme

    func startRecording(_ slot: HotKeySlot) {
        show()
        stopNavigation()
        editingSearch = false
        settingsOpen = false
        recording = slot
    }

    private func record(_ event: NSEvent, _ slot: HotKeySlot) -> Bool {
        if event.keyCode == 53 { recording = nil; return true }
        guard let key = HotKey.from(event) else { return true }
        let taken = HotKeySlot.allCases.contains {
            $0 != slot && key.keyCode == $0.saved.keyCode && key.modifiers == $0.saved.modifiers
        }
        if !taken && HotKeyCenter.shared.register(slot, key) {
            slot.store(key)
            notify(.success, ui("Yeni kısayol: \(key.label)", "New shortcut: \(key.label)"))
        } else {
            notify(.warning, ui("\(key.label) kullanılamıyor, eski kısayol geçerli", "\(key.label) is unavailable. Your old shortcut is still active."))
            if slot != .next || queue != nil { _ = HotKeyCenter.shared.register(slot, slot.saved) }
        }
        if slot == .next && queue == nil { HotKeyCenter.shared.unregister(.next) }
        recording = nil
        return true
    }

    static func wait(_ seconds: Double) async {
        try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
    }
}

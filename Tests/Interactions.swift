import AppKit

@main @MainActor
struct Interactions {
    static func check(_ passed: Bool, _ message: String, line: Int = #line) {
        guard passed else {
            print("Interactions.swift:\(line) — \(message)")
            exit(1)
        }
    }

    static func key(_ code: UInt16, _ text: String, cmd: Bool = false, repeated: Bool = false) -> NSEvent {
        NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: cmd ? .command : [],
                         timestamp: 0, windowNumber: 0, context: nil, characters: text,
                         charactersIgnoringModifiers: text, isARepeat: repeated, keyCode: code)!
    }

    static func main() async {
        checkRelease()
        checkSettings()
        checkThemes()
        let model = AppModel()
        let a = Clip(title: "Sunucu", steps: [Step(value: "host")])
        let b = Clip(title: "Hesap", steps: [Step(label: "Şifre", value: "gizli", secret: true)])
        let c = Clip(title: "Sunucu", steps: [Step(value: "port")])
        model.clips = [a, b, c]
        model.position = 1
        model.show()

        let esc = key(53, "\u{1b}")
        _ = model.handleKey(key(51, "\u{7f}", cmd: true))
        _ = model.handleKey(key(51, "\u{7f}", cmd: true, repeated: true))
        check(model.confirmDelete && model.clips == [a, b, c], "Tuş tekrarı kart silmemeli")
        _ = model.handleKey(key(18, "1", cmd: true))
        check(model.visible && model.confirmDelete && Clipboard.changeCount == 0,
              "Silme sırasında ⌘1 kopyalamamalı")
        _ = model.handleKey(esc)
        check(model.visible && !model.confirmDelete, "Esc yalnızca silmeyi iptal etmeli")

        model.requestDelete()
        model.tapCard(a)
        check(model.clips == [b, c] && Vault.saved == model.clips, "Tıklanan kart silinmeli")
        check(!model.confirmDelete && model.focused == b, "Komşu silinince seçim korunmalı")
        model.undoDelete()
        check(model.clips == [a, b, c] && Vault.saved == model.clips, "Geri al sırayı korumalı")

        _ = model.handleKey(key(3, "f", cmd: true))
        check(model.editingSearch && !model.handleKey(key(9, "v", cmd: true)),
              "Aramada ⌘V metin alanına bırakılmalı")
        model.setQuery("gizli")
        check(model.filtered.isEmpty, "Gizli değer aramada görünmemeli")
        model.setQuery("host")
        check(model.filtered == [a], "Görünür değere göre arama")
        model.setQuery("Şifre")
        check(model.filtered == [b], "Etikete göre arama")
        model.setQuery("Sunucu")
        check(model.filtered == [a, c], "Aynı başlıklı kartlar aranabilmeli")
        model.requestDelete()
        model.tapCard(c)
        check(model.clips == [a, b] && model.focused == a, "Filtrede doğru kimlik silinmeli")

        _ = model.handleKey(esc)
        check(model.query.isEmpty && model.visible, "Esc aramayı temizlemeli")
        model.requestDelete()
        _ = model.handleKey(key(36, "\r", repeated: true))
        check(model.clips == [a, b], "Enter tekrarı kart silmemeli")
        _ = model.handleKey(key(36, "\r"))
        check(model.clips == [b] && model.focused == b, "Enter seçili kartı silmeli")
        model.requestDelete()
        model.tapCard(b)
        check(model.focused == nil && model.clips.isEmpty, "Son kartı silme")
        check(model.visible && Clipboard.changeCount == 0, "Silme panoya yazmamalı")
        _ = model.handleKey(key(6, "z", cmd: true))
        check(model.clips == [b] && model.focused == b, "Son kartı geri alma")

        model.newClip(fromClipboard: false)
        model.saveDraft()
        check(model.draft != nil && model.clips == [b], "Boş kart kaydedilmemeli")
        let hidden = Step(value: "ilk\nikinci", secret: true)
        model.draft?.title = "  Yeni  "
        model.draft?.steps = [hidden]
        model.splitStep(hidden.id)
        _ = model.handleKey(key(36, "\r", cmd: true))
        let steps = model.focused?.steps ?? []
        check(model.draft == nil && model.focused?.title == "Yeni", "⌘↩ kartı kaydetmeli")
        check(steps.map(\.value) == ["ilk", "ikinci"] && steps.allSatisfy(\.secret),
              "Satırlara bölünce gizlilik korunmalı")
        model.edit()
        model.draft?.title = "İptal"
        _ = model.handleKey(esc)
        check(model.draft == nil && model.focused?.title == "Yeni", "Esc taslağı iptal etmeli")
        _ = model.handleKey(key(19, "2", cmd: true))
        check(Clipboard.text == "ikinci" && !model.visible, "Normal modda tek adım kopyalanmalı")
        model.show()
        _ = model.handleKey(key(36, "\r"))
        check(Clipboard.text == "ilk" && model.queueActive, "Enter sırayı başlatmalı")
        model.advance()
        check(Clipboard.text == "ikinci" && !model.queueActive, "Son adımda sıra kapanmalı")

        model.show()
        let initialCount = Clipboard.changeCount
        model.move(1)
        model.move(-1)
        model.move(1)
        await AppModel.wait(0.5)
        check(Clipboard.changeCount == initialCount, "Aynı karta dönünce otomatik kopyalanmamalı")
        model.requestDelete()
        model.move(-1)
        _ = model.handleKey(esc)
        await AppModel.wait(0.5)
        check(Clipboard.changeCount == initialCount, "Silme modundaki geçiş sonradan kopyalamamalı")
        model.move(1)
        await AppModel.wait(0.5)
        check(Clipboard.changeCount == initialCount + 1 && Clipboard.text == "ilk",
              "Yeni karta geçince yalnızca ilk adım kopyalanmalı")
        model.autoCopy = false
        model.move(-1)
        await AppModel.wait(0.5)
        check(Clipboard.changeCount == initialCount + 1, "Ayar kapalıyken kart değişimi panoya yazmamalı")
        model.cancelQueue()
        await checkAutomaticQueue()
        await checkStepIndicator()
        let startup = AppModel()
        let reads = Clipboard.reads
        startup.load()
        startup.show()
        startup.openSettings()
        startup.hide()
        startup.show()
        check(Clipboard.reads == reads, "Açılış ve ayarlar panoyu okumamalı")
        _ = Clipboard.write(Step(value: "yeni içerik"))
        Clipboard.concealed = true
        startup.newClip(fromClipboard: true)
        check(Clipboard.reads == reads + 1 && startup.draft?.steps.first?.value == "yeni içerik"
              && startup.draft?.steps.first?.secret == true, "Panodan ekle güncel metni bir kez okumalı ve gizliliği korumalı")
        Clipboard.concealed = false
        startup.hide()
        await checkQuick()
        await checkNotices()
        print("Pano etkileşim testleri geçti.")
    }

    static func checkNotices() async {
        let model = AppModel()
        let shortcut = key(8, "c", cmd: true)
        model.startRecording(.quick)
        _ = model.handleKey(shortcut)
        check(model.notice?.kind == .success, "Yeni kısayol başarı olarak gösterilmeli")
        model.hide()
        model.show()
        check(model.notice == nil, "Kısayol bildirimi sonraki açılışa taşınmamalı")

        model.startRecording(.quick)
        _ = model.handleKey(shortcut)
        let other = AppModel()
        other.show()
        other.notify(.success, "ok")
        other.notify(.error, "save")
        other.notify(.warning, "invalid shortcut")
        other.notify(.error, "save")
        other.notify(.error, "keychain")
        other.hide()
        other.show()
        await AppModel.wait(3.2)
        check(model.notice == nil, "Başarı bildirimi üç saniyede kapanmalı")
        check(other.notice?.message == "save", "Kritik hata zaman aşımı ve yeniden açılışta korunmalı")
        other.dismissNotice()
        check(other.notice?.message == "keychain", "Hatalar tekrarlanmadan sırayla gösterilmeli")
        other.dismissNotice()
        check(other.notice == nil, "Kapatılan hatalar tekrar gösterilmemeli")

        model.startRecording(.open)
        _ = model.handleKey(shortcut)
        check(model.notice?.kind == .warning, "Kısayol çakışması uyarı vermeli")
        model.hide()
        model.show()
        check(model.notice == nil, "Geçici uyarı yeniden gösterilmemeli")
    }

    static func checkSettings() {
        let defaults = UserDefaults.standard
        defer { defaults.set(nil, forKey: "language") }
        let model = AppModel()
        check(model.language == .system, "İlk açılışta sistem dili")
        check(AppLanguage.system.resolved(preferred: ["tr-TR"]) == .turkish, "Türkçe sistem")
        check(AppLanguage.system.resolved(preferred: ["en-GB", "tr"]) == .english, "İngilizce sistem")
        check(AppLanguage.system.resolved(preferred: ["de-DE"]) == .english, "Desteklenmeyen dil")
        let card = Clip(title: "İş", steps: [Step(label: "Adres", value: "test")])
        model.clips = [card]
        model.show()
        model.edit()
        _ = model.handleKey(key(43, ",", cmd: true))
        check(model.settingsOpen, "⌘, ayarları açmalı")
        model.language = .english
        check(model.ui.steps(1) == "1 step" && AppModel().ui.steps(3) == "3 steps", "English selection")
        model.language = .turkish
        check(AppModel().ui.steps(1) == "1 adım", "Türkçe seçimi")
        _ = model.handleKey(key(36, "\r", cmd: true))
        _ = model.handleKey(key(53, "\u{1b}"))
        check(!model.settingsOpen && model.visible && model.draft == card && model.clips == [card],
              "Ayarlar kartı ve taslağı değiştirmemeli")
        model.openSettings(.permissions)
        check(model.settingsOpen && model.settingsTab == .permissions, "İzinler doğrudan açılmalı")
        model.openSettings()
        check(model.settingsTab == .general, "Ayarlar Genel sekmesinde açılmalı")
        model.hide()
        check(!model.settingsOpen, "Panel kapatılınca ayarlar kapanmalı")
        defaults.set("unknown", forKey: "language")
        check(AppModel().language == .system, "Geçersiz tercihte sistem diline dön")
    }

    static func checkThemes() {
        let defaults = UserDefaults.standard
        let previous = defaults.object(forKey: "theme")
        defer { defaults.set(previous, forKey: "theme") }
        defaults.set(nil, forKey: "theme")
        let model = AppModel()
        check(model.theme == .jarvis, "İlk açılışta Jarvis seçilmeli")
        check(model.backgroundTransparency == 45, "Jarvis varsayılan saydamlığı")
        model.backgroundTransparency = 75
        model.theme = .minimal
        check(model.backgroundTransparency == 17, "Minimal varsayılan saydamlığı")
        model.backgroundTransparency = 108
        let restored = AppModel()
        check(restored.backgroundTransparency == 100, "Saydamlık üst sınırı ve kalıcılık")
        restored.theme = .jarvis
        check(restored.backgroundTransparency == 75, "Temaların ayrı saydamlık tercihleri")
        restored.backgroundTransparency = -5
        check(restored.backgroundTransparency == 0, "Saydamlık alt sınırı")
        let draft = Clip(title: "Taslak", steps: [Step(value: "Kaydedilmedi")])
        model.draft = draft
        for theme in [Theme.minimal, .amber, .jarvis] {
            model.theme = theme
            check(model.draft == draft, "Tema değişince taslak korunmalı")
            check(AppModel().theme == theme, "Yeniden açınca seçilen tema yüklenmeli")
        }
        defaults.set("unknown", forKey: "theme")
        check(AppModel().theme == .jarvis, "Geçersiz tema ayarında Jarvis yüklenmeli")
    }

    static func checkStepIndicator() async {
        let defaults = UserDefaults.standard
        let previous = defaults.object(forKey: "showStepIndicator")
        defer { defaults.set(previous, forKey: "showStepIndicator") }
        let model = AppModel()
        model.showStepIndicator = true
        let card = Clip(title: "private-title", steps: ["a", "b", "c", "d"].map {
            Step(label: "private-label", value: $0)
        })
        model.copyAndClose(card)
        check(model.hud?.index == 0 && model.hud?.hint.contains("private") == false,
              "Gösterge kart adı veya etiket içermemeli")
        await AppModel.wait(1.5)
        model.advance()
        await AppModel.wait(1.8)
        check(model.hud?.index == 1, "Yeni adım gösterge süresini yenilemeli")
        await AppModel.wait(1.5)
        check(model.hud == nil && model.queueActive && Clipboard.text == "b",
              "Gösterge kaybolurken sıra ve pano korunmalı")
        model.advance()
        check(model.hud?.index == 2, "İlerleyince gösterge tekrar görünmeli")
        model.showStepIndicator = false
        check(model.hud == nil && !AppModel().showStepIndicator, "Kapatma tercihi saklanmalı")
        model.advance()
        check(model.hud == nil && Clipboard.text == "d", "Gösterge kapalıyken sıra tamamlanmalı")
    }

    static func checkAutomaticQueue() async {
        let model = AppModel()
        let card = Clip(title: "Bağlantı", steps: ["sunucu", "ad", "parola"].map { Step(value: $0) })
        model.clips = [card]
        func start() {
            model.show()
            model.copyAndClose(card)
            check(!model.visible && model.queueActive && Clipboard.text == "sunucu",
                  "Kartı kopyalayıp kapatınca ilk adım hazır olmalı")
        }

        PasteWatcher.trusted = true
        start()
        check(PasteWatcher.monitoring, "İzin varsa yapıştırma izlenmeli")
        PasteWatcher.simulatePaste()
        check(Clipboard.text == "sunucu", "Hedef uygulama ilk değeri okuyabilmeli")
        await AppModel.wait(0.3)
        check(Clipboard.text == "ad" && model.queueActive, "İlk ⌘V ikinci adımı hazırlamalı")
        PasteWatcher.simulatePaste()
        await AppModel.wait(0.3)
        check(Clipboard.text == "parola" && !model.queueActive && !PasteWatcher.monitoring,
              "İkinci ⌘V son adımı hazırlayıp izlemeyi durdurmalı")

        start()
        PasteWatcher.simulatePaste()
        model.cancelQueue()
        PasteWatcher.simulatePaste()
        await AppModel.wait(0.3)
        check(Clipboard.text == "sunucu" && !model.queueActive && !PasteWatcher.monitoring,
              "İptalden sonra bekleyen veya yeni yapıştırma sırayı ilerletmemeli")

        start()
        PasteWatcher.simulatePaste()
        _ = Clipboard.write(Step(value: "dışarıdan"))
        await AppModel.wait(0.3)
        check(Clipboard.text == "dışarıdan" && !model.queueActive && !PasteWatcher.monitoring,
              "Yapıştırmadan sonra başka uygulamanın kopyaladığı değer korunmalı")

        PasteWatcher.trusted = false
        start()
        check(!PasteWatcher.monitoring, "İzin verilmeden izleme başlamamalı")
        check(model.hud?.hint.contains(model.ui("Ayarlar → İzinler", "Settings → Permissions")) == true,
              "İzin yoksa ayarlara yönlendirmeli")
        PasteWatcher.failStart = true
        PasteWatcher.trusted = true
        await AppModel.wait(1)
        check(model.hud?.hint.contains(model.ui("Otomatik geçiş başlamadı", "Auto-advance unavailable")) == true,
              "İzin varken izleme hatası izin eksikliği gibi gösterilmemeli")
        PasteWatcher.trusted = false
        PasteWatcher.failStart = false
        await AppModel.wait(1)
        check(model.hud?.hint.contains(model.ui("Ayarlar → İzinler", "Settings → Permissions")) == true,
              "İzin değişikliği mevcut adımda görünmeli")
        PasteWatcher.trusted = true
        await AppModel.wait(1)
        check(PasteWatcher.monitoring, "Sonradan verilen izin mevcut sırada çalışmalı")
        PasteWatcher.simulatePaste()
        await AppModel.wait(0.3)
        check(Clipboard.text == "ad", "İzin verildikten sonra ⌘V sırayı ilerletmeli")

        PasteWatcher.trusted = false
        await AppModel.wait(1)
        check(!PasteWatcher.monitoring && model.queueActive && Clipboard.text == "ad",
              "İzin geri alındığında izleme durmalı ve adım korunmalı")
        PasteWatcher.trusted = true
        await AppModel.wait(1)
        model.show()
        model.copyOnly(card.steps[0], of: card)
        PasteWatcher.simulatePaste()
        await AppModel.wait(0.3)
        check(Clipboard.text == "sunucu" && !model.queueActive && !PasteWatcher.monitoring,
              "Tek adım kopyalanınca önceki sıra durmalı ve yeni sıra başlamamalı")
        PasteWatcher.trusted = false
    }
}

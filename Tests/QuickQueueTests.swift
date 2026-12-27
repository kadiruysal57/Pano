import AppKit
import SwiftUI

extension Interactions {
    static func checkQueuePanel() {
        let area = CGRect(x: -1440, y: 40, width: 1440, height: 860)
        let initial = QueuePanel.layout(in: area, position: nil, count: nil)
        check(initial.header.maxX == area.maxX - 16 && initial.header.maxY == area.maxY - 12,
              "İlk kullanımda gösterge sağ üstte açılmalı")
        let expanded = QueuePanel.layout(in: area, position: nil, count: 0)
        check(expanded.edge == .bottom && expanded.header == initial.header, "Liste başlığı kaydırmamalı")
        let origin = CGPoint(x: -920, y: 54)
        let position = QueuePanel.Position(display: 2, origin: origin, area: area)
        let data = try! JSONEncoder().encode(position)
        let saved = try! JSONDecoder().decode(QueuePanel.Position.self, from: data)
        let long = QueuePanel.layout(in: area, position: saved, count: 100)
        check(saved.display == 2 && long.header.origin == origin, "Konum ve ekran korunmalı")
        check(long.edge == .top && area.contains(long.frame), "Alt kenarda liste yukarı açılmalı")
        check(long.frame == QueuePanel.layout(in: area, position: saved, count: 6).frame,
              "Altı öğeden sonra liste kaydırılmalı")
        let settings = AppModel()
        settings.queuePosition = saved
        let restored = AppModel()
        check(restored.queuePosition?.display == 2, "Gösterge konumu yeniden açılışta korunmalı")
        restored.resetQueuePosition()
        let defaults = AppModel()
        check(restored.queuePosition == nil && defaults.queuePosition == nil,
              "Sıfırlama kayıtlı konumu da kaldırmalı")
        check(QueuePanel.layout(in: area, position: defaults.queuePosition, count: 5).header == initial.header,
              "Sıfırlanan önizleme sağ üstte açılmalı")
        let smaller = CGRect(x: 0, y: 0, width: 800, height: 600)
        let outside = QueuePanel.Position(display: 1, origin: CGPoint(x: 900, y: -100), area: area)
        check(smaller.contains(QueuePanel.layout(in: smaller, position: outside, count: 3).frame),
              "Ekran değiştiğinde gösterge görünür kalmalı")
    }

    static func checkQuick() async {
        checkQueuePanel()
        let model = AppModel()
        let saved = Vault.saved
        let pair = Clip(title: "Login", steps: [Step(value: "user"), Step(value: "pwd", secret: true)])
        model.clips = [Clip(title: "A"), pair]
        PasteWatcher.trusted = true
        let paste = CGEvent(keyboardEventSource: nil, virtualKey: 9, keyDown: true)!
        paste.flags = .maskCommand
        check(QuickKey.match(paste) == .paste, "⌘V otomatik geçişi tetiklemeli")
        paste.flags = [.maskAlternate, .maskShift]
        check(QuickKey.match(paste) == nil, "⌥⇧V yapıştırma sayılmamalı")
        let values = ["A", "B", "C", "D", "E"]
        model.quickShortcut()
        for item in values {
            _ = Clipboard.write(Step(value: item))
            if item != values.last { await AppModel.wait(0.14) }
        }
        for (index, item) in values.enumerated() {
            check(!QuickTap.press() && Clipboard.text == item, "Doğrudan ⌘V ile sırayla yapıştır")
            await AppModel.wait(0.12)
            check(!model.collecting && !model.visible && (model.quick?.steps.count ?? 0) == 4 - index,
                  "Pano kendi yazdığını toplamamalı ve her basışta tek öğe tüketmeli")
        }
        check(!model.queueActive, "Beşinci ⌘V sırayı kapatmalı")
        model.quickShortcut()
        for value in values {
            _ = Clipboard.write(Step(value: value))
            model.captureQuick()
        }
        model.previewEdge = .bottom
        model.moveQuick(IndexSet(integer: 0), to: 5)
        model.moveQuick(IndexSet(integer: 2), to: 0)
        model.queuePosition = QueuePanel.Position(display: 1, origin: .zero,
                                                  area: CGRect(x: 0, y: 0, width: 900, height: 600))
        model.resetQueuePosition()
        check(!model.visible && model.collecting && Clipboard.text == "E",
              "Önizlemeden sıralama ve konum sıfırlama panoyu değiştirmemeli")
        for value in ["D", "B", "C", "E", "A"] {
            _ = QuickTap.press()
            check(Clipboard.text == value, "Yapıştırma önizlemedeki sırayı izlemeli")
            model.moveQuick(IndexSet(integer: 0), to: 2)
        }
        check(!model.queueActive, "Sıralanan liste son öğede kapanmalı")
        _ = Clipboard.write(Step(value: "old"))
        model.quickShortcut()
        check(model.collecting && model.quick?.steps.isEmpty == true, "Eski pano içeriği alınmamalı")
        _ = Clipboard.write(Step(value: "one\ntwo"))
        await AppModel.wait(0.15)
        check(model.quick?.steps.count == 1, "Çok satırlı tek öğe")
        Clipboard.concealed = true
        _ = Clipboard.write(Step(value: "skip"))
        model.captureQuick()
        Clipboard.concealed = false
        _ = Clipboard.write(Step(value: "one\ntwo"))
        model.quickShortcut()
        check(model.quick?.steps.count == 2, "Aynı metin iki kez alınmalı, gizli pano atlanmalı")
        model.selectQuick(false)
        model.move(1)
        await AppModel.wait(0.45)
        check(Clipboard.text == "one\ntwo" && model.collecting, "Gezinme sırayı değiştirmemeli")
        model.copyAndClose(pair)
        model.copyOnly(pair.steps[1], of: pair)
        model.quickShortcut()
        check(Set(model.quick!.steps.map(\.id)).count == 5, "Kart ve tek adım benzersiz olmalı")
        model.removeQuick(model.quick!.steps[1].id)
        model.moveQuick(IndexSet(integer: 1), to: 0)
        model.saveQuick()
        check(model.draft?.steps.map(\.value) == ["user", "one\ntwo", "pwd", "pwd"]
              && model.draft?.steps.last?.secret == true && Vault.saved == saved, "Taslak gizliliği korumalı")
        model.cancelEdit()
        _ = QuickTap.press()
        check(model.collecting, "Pano açıkken yapıştırma sırayı tüketmemeli")
        model.hide()
        _ = Clipboard.write(Step(value: "last"))
        for value in ["user", "one\ntwo", "pwd", "pwd", "last"] {
            check(!QuickTap.press() && Clipboard.text == value, "⌘V hedefe iletilmeden doğru metin hazır olmalı")
        }
        check(!model.queueActive && !QuickTap.press(escape: true), "Son öğede izleme bitmeli")
        model.beginQuick()
        check(QuickTap.press(escape: true) && !model.queueActive, "Esc iptal etmeli")
        model.beginQuick()
        model.copyAndClose(pair)
        _ = QuickTap.press()
        _ = Clipboard.write(Step(value: "external"))
        _ = QuickTap.press()
        check(Clipboard.text == "external" && !model.queueActive, "Yeni kopyalamayı ezmemeli")
        PasteWatcher.trusted = false
        model.beginQuick()
        model.copyAndClose(pair)
        check(model.quick?.automatic == false, "İzin yokken otomatik geçiş gösterilmemeli")
        PasteWatcher.trusted = true
        await AppModel.wait(0.85)
        check(model.quick?.automatic == true && model.quick?.steps.count == 2, "Sonradan izin verilince sıra korunmalı")
        _ = QuickTap.press()
        check(Clipboard.text == "user", "İzin verildikten sonra ilk öğe")
        PasteWatcher.trusted = false
        await AppModel.wait(0.85)
        check(model.quick?.automatic == false && model.quick?.steps.count == 1, "İzin kaybında kalan öğe korunmalı")
        PasteWatcher.trusted = true
        await AppModel.wait(0.85)
        _ = QuickTap.press()
        check(Clipboard.text == "pwd" && !model.queueActive, "İzin geri gelince kalan öğeden devam etmeli")
        PasteWatcher.trusted = false
        model.beginQuick()
        model.copyAndClose(pair)
        model.quickShortcut()
        check(PasteWatcher.requests == 1, "İzin penceresi her sırada tekrar açılmamalı")
        model.prepareQuick()
        check(Clipboard.text == "user" && model.quick == nil, "İzinsiz elle başlatma")
        model.advance()
        check(Clipboard.text == "pwd" && !model.queueActive, "İzinsiz ilerleme")
    }
}

import SwiftUI

struct QuickQueueView: View {
    @ObservedObject var model: AppModel
    @Environment(\.panoLanguage) private var ui
    @Environment(\.panoTheme) private var theme

    var body: some View {
        VStack(spacing: 18) {
            if let session = model.quick {
                HStack {
                    Label(model.collecting ? ui("Toplanıyor", "Collecting") : ui("Yapıştırılıyor", "Pasting"),
                          systemImage: model.collecting ? "record.circle" : "bolt.fill")
                        .foregroundColor(theme.accent)
                    Text("· \(session.steps.count)").monospacedDigit()
                    Spacer()
                    HUDButton(title: ui("Temizle", "Clear"), key: "esc", icon: "trash", tint: theme.danger) {
                        model.cancelQueue()
                    }
                }
                if session.steps.isEmpty {
                    Text(ui("Pano’yu gizleyip ⌘C ile metin kopyala veya kartlarından ekle.",
                            "Hide Pano and copy text with ⌘C, or add a saved card."))
                        .padding(.vertical, 32)
                } else {
                    List {
                        ForEach(Array(session.steps.enumerated()), id: \.element.id) { index, step in
                            HStack(spacing: 12) {
                                Text("\(index + 1)").font(theme.detailFont(13)).foregroundColor(theme.accent)
                                if step.secret { Image(systemName: "lock.fill").foregroundColor(theme.warning) }
                                if !step.label.isEmpty { Text(step.label).foregroundColor(theme.dim) }
                                Text(step.secret ? "••••••••" : step.value).lineLimit(1)
                                Spacer()
                                if model.collecting {
                                    IconControl(icon: "minus.circle", label: ui("Sıradan çıkar", "Remove from queue")) {
                                        model.removeQuick(step.id)
                                    }
                                }
                            }
                            .moveDisabled(!model.collecting)
                            .listRowBackground(Color.clear)
                        }
                        .onMove(perform: model.moveQuick)
                    }
                    .listStyle(.plain)
                    .scrollContentBackground(.hidden)
                    .frame(maxHeight: 320)
                }
                if model.collecting {
                    HStack {
                        HUDButton(title: ui("Karttan ekle", "Add from cards"), key: "", icon: "plus") {
                            model.selectQuick(false)
                        }
                        Spacer()
                        HUDButton(title: ui("Kart olarak kaydet", "Save as card"), key: "", icon: "square.and.arrow.down") {
                            model.saveQuick()
                        }.disabled(session.steps.isEmpty)
                    }
                }
                Divider()
                if !session.automatic {
                    Button {
                        model.openSettings(.permissions)
                    } label: {
                        Label(ui("Otomatik geçiş kapalı · İzinleri kontrol et",
                                 "Auto-advance off · Check permissions"), systemImage: "exclamationmark.circle")
                    }.buttonStyle(.plain).foregroundColor(theme.warning)
                }
                if !session.automatic {
                    Text(ui("İzin verildiğinde ⌘V otomatik çalışır. Elle ilerlemek için \(HotKeySlot.next.saved.label) kullanabilirsin.",
                            "⌘V starts working when access is granted. Use \(HotKeySlot.next.saved.label) to advance manually."))
                        .foregroundColor(theme.dim)
                } else if model.collecting {
                    Text(ui("İlk ⌘V ilk metni yapıştırır. Sonraki her ⌘V bir öğe ilerler.",
                            "The first ⌘V pastes the first item. Each following ⌘V pastes the next."))
                        .foregroundColor(theme.dim)
                }
                HStack {
                    if !session.automatic {
                        HUDButton(title: ui("Elle yapıştırmaya geç", "Switch to manual"), key: "",
                                  icon: "hand.tap") { model.prepareQuick() }
                            .disabled(session.steps.isEmpty)
                    }
                    HUDButton(title: ui("Pano’yu gizle", "Hide Pano"), key: HotKeySlot.open.saved.label,
                              icon: "eye.slash", primary: true) { model.hide() }
                }
            } else {
                Image(systemName: "bolt.fill").font(.system(size: 36)).foregroundColor(theme.accent)
                Text(ui("Kopyala, sırayla yapıştır", "Copy and paste in order"))
                    .font(.system(size: 24, weight: .semibold, design: theme.titleDesign))
                Text(ui("⌘C ile metinleri topla, ⌘V ile sırayla yapıştır.\nSon öğeden sonra geçici liste silinir.",
                        "Collect text with ⌘C and paste in order with ⌘V.\nThe temporary list clears after the last item."))
                    .foregroundColor(theme.dim).lineSpacing(5)
                if !PasteWatcher.trusted {
                    Button(ui("Otomatik yapıştırma için Erişilebilirlik izni ver", "Enable Accessibility for automatic pasting")) {
                        model.openSettings(.permissions)
                    }.buttonStyle(.plain).foregroundColor(theme.accent)
                    Text(ui("İzin verdikten sonra ilk ⌘V ile doğrudan yapıştır.", "Once allowed, press ⌘V to paste the first item."))
                }
                HUDButton(title: ui("Toplamaya başla", "Start collecting"), key: HotKeySlot.quick.saved.label,
                          icon: "record.circle", primary: true) { model.beginQuick() }
                Text(ui("Kartlar sekmesinde seçtiğin kart veya satır da sıraya eklenir.",
                        "Select a card or a single row in Cards to add it to your queue."))
                    .font(.caption).foregroundColor(theme.dim)
            }
        }
        .font(.system(size: 14, weight: .medium))
        .foregroundColor(theme.text)
        .multilineTextAlignment(.center)
        .padding(26)
        .frame(maxWidth: 560)
        .consolePanel()
        .padding(.horizontal, 24)
    }
}

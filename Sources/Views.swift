import SwiftUI

struct RootView: View {
    @ObservedObject var model: AppModel
    private var theme: Theme { model.theme }

    var body: some View {
        ZStack {
            if model.visible {
                ConsoleBackground(tint: model.confirmDelete ? theme.danger : theme.accent,
                                  deckVisible: model.recording == nil && model.draft == nil && !model.quickTab,
                                  transparency: model.backgroundTransparency)
                Color.clear.contentShape(Rectangle())
                    .onTapGesture { if model.draft == nil { model.hide() } }

                VStack(alignment: .trailing, spacing: 0) {
                    ZStack {
                        if model.recording != nil {
                            RecordingView()
                        } else if model.draft != nil {
                            EditorView(model: model).padding(24)
                        } else {
                            DeckView(model: model)
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)

                    if let notice = model.notice, !model.settingsOpen {
                        NoticeBanner(notice: notice, dismiss: model.dismissNotice)
                            .padding(.horizontal, 24)
                            .padding(.bottom, 18)
                            .transition(.opacity)
                    }
                }
                .animation(.easeOut(duration: 0.2), value: model.notice != nil)
                .disabled(model.settingsOpen)
                .allowsHitTesting(!model.settingsOpen)
                .accessibilityHidden(model.settingsOpen)

                if model.settingsOpen {
                    GeometryReader { proxy in
                        Color.black.opacity(0.13).contentShape(Rectangle()).onTapGesture { model.settingsOpen = false }
                        SettingsPanel(model: model)
                            .padding(.leading, proxy.size.width < 940 ? 24 : 42)
                            .padding(.top, proxy.size.height < 690 ? 74 : 100)
                    }
                }
            }
        }
        .ignoresSafeArea()
        .preferredColorScheme(theme.colorScheme)
        .environment(\.colorScheme, theme.colorScheme)
        .environment(\.panoTheme, theme)
        .environment(\.panoLanguage, model.ui)
        .environment(\.locale, Locale(identifier: model.ui.rawValue))
        .tint(theme.accent)
    }
}

private struct NoticeBanner: View {
    @Environment(\.panoTheme) private var theme
    @Environment(\.panoLanguage) private var ui
    let notice: AppNotice
    let dismiss: () -> Void

    private var style: (icon: String, color: Color) {
        switch notice.kind {
        case .success:
            return ("checkmark.circle.fill", theme == .minimal
                    ? Color(red: 0.06, green: 0.45, blue: 0.24)
                    : Color(red: 0.4, green: 0.9, blue: 0.6))
        case .warning: return ("exclamationmark.triangle.fill", theme.warning)
        case .error: return ("xmark.octagon.fill", theme.danger)
        }
    }

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: style.icon)
                .font(.system(size: 16))
                .foregroundColor(style.color)
            Text(notice.message)
                .font(.system(size: 13, weight: .medium))
                .foregroundColor(theme.text)
                .fixedSize(horizontal: false, vertical: true)
            Button(action: dismiss) {
                Image(systemName: "xmark")
                    .frame(width: 28, height: 28)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .foregroundColor(theme.dim)
            .accessibilityLabel(ui("Bildirimi kapat", "Dismiss notification"))
        }
        .padding(.leading, 14).padding(.trailing, 6).padding(.vertical, 7)
        .consolePanel(tint: style.color)
        .frame(maxWidth: 440, alignment: .trailing)
    }
}

struct RecordingView: View {
    @Environment(\.panoLanguage) private var ui
    @Environment(\.panoTheme) private var theme
    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "keyboard").font(.system(size: 34)).foregroundColor(theme.accent)
            Text(ui("Yeni kısayola bas", "Press a new shortcut"))
                .font(.system(size: 26, weight: .semibold))
                .foregroundColor(theme.text)
            Text(ui("⌘, ⌥ veya ⌃ ile bir tuş ya da tek başına bir F tuşu seç.", "Press a key with ⌘, ⌥ or ⌃, or a function key on its own."))
                .foregroundColor(theme.dim)
            KeyCap(key: ui("esc  Vazgeç", "esc  Cancel"))
        }
        .padding(36)
        .consolePanel()
    }
}

struct DeckView: View {
    @ObservedObject private var maintenance = Maintenance.shared
    @Environment(\.panoLanguage) private var ui
    @Environment(\.panoTheme) private var theme
    @ObservedObject var model: AppModel

    var body: some View {
        GeometryReader { proxy in
            let small = proxy.size.height < 690
            let narrow = proxy.size.width < 900
            let list = model.filtered
            VStack(spacing: small ? 8 : 18) {
                header(width: proxy.size.width)
                if model.quickTab {
                    QuickQueueView(model: model)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    SearchBar(model: model).frame(width: narrow ? 250 : 354)
                    ZStack {
                        if list.isEmpty {
                            emptyState
                        } else {
                            CardDeck(model: model, clips: list)
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    navigation(count: list.count)
                    footer(compact: narrow)
                }
            }
            .padding(.top, small ? 22 : 46)
            .padding(.bottom, small ? 16 : 32)
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
    }

    private func header(width: CGFloat) -> some View {
        let compact = width < 940
        return HStack(spacing: 12) {
            HStack(spacing: compact ? 10 : 18) {
                HStack(spacing: 10) {
                    Image(systemName: "square.stack.3d.up.fill")
                        .font(.system(size: 24, weight: .medium))
                        .foregroundColor(theme.accent)
                        .shadow(color: theme.accent.opacity(theme == .jarvis ? 0.35 : 0), radius: 7)
                    if width >= 800 {
                        Text("PANO")
                            .font(.system(size: 18, weight: .bold, design: theme.titleDesign))
                            .tracking(theme == .minimal ? 2 : 4)
                            .frame(width: 70, alignment: .leading)
                            .foregroundColor(theme.text)
                    }
                }
                HUDButton(title: compact ? "" : ui("Ayarlar", "Settings"), key: "", icon: "gearshape") {
                    model.openSettings()
                }
                .help(ui("Ayarlar (⌘,)", "Settings (⌘,)"))
                .accessibilityLabel(ui("Ayarlar", "Settings"))
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            HStack(spacing: 4) {
                HUDButton(title: ui("Kartlar", "Cards"), key: "", icon: "square.stack", primary: !model.quickTab) {
                    model.selectQuick(false)
                }
                .disabled(model.quick != nil && !model.collecting)
                .help(ui("Kaydet ve tekrar kullan", "Save and reuse"))
                HUDButton(title: ui("Hızlı Sıra", "Quick Queue"),
                          key: model.quick.map { String($0.steps.count) } ?? (compact ? "" : HotKeySlot.quick.saved.label),
                          icon: model.collecting ? "record.circle" : "bolt.fill", primary: model.quickTab) {
                    model.selectQuick(true)
                }
                .help(ui("Geçici bir listeye kopyala", "Collect a temporary list"))
            }
            .padding(4).consolePanel()

            HStack(spacing: 12) {
                if let version = maintenance.available {
                    IconControl(icon: "arrow.down.circle.fill", label: ui("Pano \(version) hazır", "Pano \(version) available")) {
                        model.openSettings(.maintenance)
                    }
                }
                IconControl(icon: "xmark", label: ui("Pano’yu kapat (Esc)", "Close Pano (Esc)")) { model.hide() }
            }
            .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .padding(.horizontal, compact ? 24 : 42)
    }

    @ViewBuilder private func navigation(count: Int) -> some View {
        HStack(spacing: 16) {
            if let deleted = model.deleted, !model.confirmDelete {
                Text(ui("“\(deleted.clip.title)” silindi", "Deleted “\(deleted.clip.title)”"))
                    .foregroundColor(theme.text)
                    .lineLimit(1).truncationMode(.middle)
                HUDButton(title: ui("Geri al", "Undo"), key: "⌘Z", icon: "arrow.uturn.backward") { model.undoDelete() }
                    .fixedSize()
            } else if count > 1 {
                IconControl(icon: "chevron.left", label: ui("Önceki kart (←)", "Previous card (←)")) { model.move(-1) }
                    .disabled(model.focusIndex == 0)
                Text("\(model.focusIndex + 1) / \(count)")
                    .font(theme.detailFont(13))
                    .foregroundColor(theme.text)
                    .accessibilityLabel(ui("\(count) karttan \(model.focusIndex + 1). kart", "Card \(model.focusIndex + 1) of \(count)"))
                IconControl(icon: "chevron.right", label: ui("Sonraki kart (→)", "Next card (→)")) { model.move(1) }
                    .disabled(model.focusIndex == count - 1)
            }
        }
        .frame(height: 38)
        .padding(.horizontal, model.deleted == nil ? 4 : 12)
        .background {
            if count > 1 || model.deleted != nil {
                Capsule().fill(theme.panel)
                    .overlay(Capsule().strokeBorder(theme.dim.opacity(0.2)))
            }
        }
        .frame(maxWidth: 400)
    }

    private func footer(compact: Bool) -> some View {
        HStack(spacing: 6) {
            if model.confirmDelete {
                Label(ui("Silinecek karta tıkla", "Click a card to delete it"), systemImage: "trash")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(theme.danger)
                    .padding(.horizontal, 12)
                HUDButton(title: ui("Vazgeç", "Cancel"), key: "esc", icon: "xmark") { model.confirmDelete = false }
            } else {
                HUDButton(title: ui("Yeni kart", "New card"), key: compact ? "" : "⌘N", icon: "plus", primary: model.clips.isEmpty) {
                    model.newClip(fromClipboard: false)
                }
                if model.quick == nil {
                    HUDButton(title: ui("Panodan ekle", "Add from clipboard"), key: compact ? "" : "⌘V", icon: "doc.on.clipboard") {
                        model.newClip(fromClipboard: true)
                    }
                }
                if model.focused != nil {
                    Rectangle().fill(theme.dim.opacity(0.23)).frame(width: 1, height: 24)
                        .padding(.horizontal, 6)
                    HUDButton(title: ui("Düzenle", "Edit"), key: compact ? "" : "⌘E", icon: "pencil") { model.edit() }
                    HUDButton(title: ui("Sil", "Delete"), key: compact ? "" : "⌘⌫", icon: "trash", tint: theme.danger) {
                        model.requestDelete()
                    }
                }
            }
        }
        .padding(8)
        .consolePanel(tint: model.confirmDelete ? theme.danger : theme.accent)
    }

    private var emptyState: some View {
        VStack(spacing: 16) {
            Image(systemName: model.query.isEmpty ? "square.stack.3d.up" : "magnifyingglass")
                .font(.system(size: 36)).foregroundColor(theme.accent)
            Text(model.query.isEmpty ? ui("İlk kartını oluştur", "Create your first card") : ui("Eşleşen kart yok", "No matching cards"))
                .font(.system(size: 24, weight: .semibold)).foregroundColor(theme.text)
            if model.query.isEmpty {
                Text(ui("Yeni bir kart aç veya panodaki metni ekle.", "Create a card or import text from your clipboard."))
                    .foregroundColor(theme.dim)
            } else {
                HUDButton(title: ui("Aramayı temizle", "Clear search"), key: "esc", icon: "xmark") {
                    model.editingSearch = false
                    model.setQuery("")
                }
            }
        }
        .padding(32)
        .consolePanel()
    }
}

private struct SearchBar: View {
    @Environment(\.panoLanguage) private var ui
    @Environment(\.panoTheme) private var theme
    @ObservedObject var model: AppModel
    @FocusState private var editing: Bool

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "magnifyingglass").foregroundColor(theme.accent)
            if model.editingSearch {
                TextField(ui("Kart veya adım ara", "Search cards or steps"), text: Binding(get: { model.query }, set: model.setQuery))
                    .textFieldStyle(.plain)
                    .focused($editing)
                    .onAppear { editing = true }
                    .onChange(of: editing) { focused in if !focused { model.editingSearch = false } }
            } else {
                Text(model.query.isEmpty ? ui("Kart veya adım ara", "Search cards or steps") : model.query)
                    .foregroundColor(model.query.isEmpty ? theme.dim : theme.text)
                    .lineLimit(1).truncationMode(.head)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            if !model.query.isEmpty {
                Button {
                    model.setQuery("")
                } label: {
                    Image(systemName: "xmark.circle.fill").frame(width: 24, height: 26)
                }.buttonStyle(.plain).accessibilityLabel(ui("Aramayı temizle", "Clear search"))
            } else if !model.editingSearch {
                KeyCap(key: "⌘F").foregroundColor(theme.dim)
            }
        }
        .font(.system(size: 14))
        .padding(.horizontal, 15)
        .frame(height: 44)
        .background(theme.panel, in: RoundedRectangle(cornerRadius: 13))
        .overlay(RoundedRectangle(cornerRadius: 13)
            .strokeBorder(theme.accent.opacity(model.editingSearch ? 0.8 : 0.27))
            .allowsHitTesting(false))
        .contentShape(Rectangle())
        .onTapGesture { if !model.editingSearch { model.beginSearch() } }
        .accessibilityAction { model.beginSearch() }
    }
}

struct QueueHUD: View {
    @ObservedObject var model: AppModel
    let togglePreview: () -> Void
    private var theme: Theme { model.theme }

    @Environment(\.accessibilityReduceTransparency) private var reduced

    var body: some View {
        if let hud = model.hud {
            VStack(spacing: 0) {
                if model.previewEdge == .top { preview }
                if model.collecting {
                    Button(action: togglePreview) {
                        header(hud)
                            .frame(maxWidth: .infinity)
                            .frame(height: QueuePanel.headerSize.height)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .help(model.ui("Liste için tıkla, taşımak için sürükle", "Click to toggle the list, drag to move"))
                } else {
                    header(hud).padding(.vertical, 8)
                }
                if model.previewEdge == .bottom { preview }
            }
            .background(theme.panel.opacity(reduced ? 1 : model.previewEdge == nil ? 0.78 : 0.96), in: RoundedRectangle(cornerRadius: 14))
            .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(theme.accent.opacity(0.2)))
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
        }
    }

    private func header(_ hud: HUDState) -> some View {
        HStack(spacing: 8) {
            Image(systemName: model.collecting ? "record.circle" : "checkmark.circle.fill")
                .foregroundColor(theme.accent)
                .accessibilityHidden(true)
            Text(hud.hint)
                .font(.system(size: 12, weight: .medium))
                .foregroundColor(theme.text)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
            if model.collecting {
                Spacer(minLength: 0)
                Image(systemName: model.previewEdge == nil ? "list.bullet" : "xmark")
                    .foregroundColor(theme.accent)
                    .accessibilityLabel(model.previewEdge == nil ? model.ui("Listeyi göster", "Show list") : model.ui("Listeyi gizle", "Hide list"))
            }
            if hud.count > 1 {
                Text("\(hud.index + 1)/\(hud.count)")
                    .font(.system(size: 12, weight: .semibold).monospacedDigit())
                    .foregroundColor(theme.accent)
                    .fixedSize()
            }
        }
        .padding(.horizontal, 12)
    }

    private var preview: some View {
        let steps = model.quick?.steps ?? []
        return Group {
            if steps.isEmpty {
                Text(model.ui("⌘C ile metin kopyala", "Copy text with ⌘C"))
                    .frame(maxWidth: .infinity, minHeight: 26, alignment: .leading)
                    .padding(.horizontal, 12)
            } else {
                List {
                    ForEach(Array(steps.enumerated()), id: \.element.id) { index, step in
                        HStack(spacing: 7) {
                            Image(systemName: "line.3.horizontal")
                                .foregroundColor(theme.dim)
                                .accessibilityHidden(true)
                            Text("\(index + 1)").monospacedDigit().foregroundColor(theme.accent)
                            if step.secret {
                                Image(systemName: "lock.fill").foregroundColor(theme.warning)
                                Text("••••••••")
                            } else {
                                Text(verbatim: step.value).lineLimit(1)
                            }
                            Spacer(minLength: 0)
                        }
                        .frame(height: 26)
                        .contentShape(Rectangle())
                        .help(model.ui("Sıralamak için sürükle", "Drag to reorder"))
                        .listRowInsets(EdgeInsets(top: 0, leading: 10, bottom: 0, trailing: 10))
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                    }
                    .onMove(perform: model.moveQuick)
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
                .environment(\.defaultMinListRowHeight, 26)
            }
        }
        .font(.system(size: 12))
        .foregroundColor(theme.text)
        .padding(.vertical, 6)
    }
}

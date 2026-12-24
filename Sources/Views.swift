import SwiftUI

struct RootView: View {
    @ObservedObject var model: AppModel
    private var theme: Theme { model.theme }

    var body: some View {
        ZStack {
            if model.visible {
                ConsoleBackground(tint: model.confirmDelete ? theme.danger : theme.accent,
                                  deckVisible: model.recording == nil && model.draft == nil,
                                  transparency: model.backgroundTransparency)
                Color.clear.contentShape(Rectangle())
                    .onTapGesture { if model.draft == nil { model.hide() } }

                if model.recording != nil {
                    RecordingView()
                } else if model.draft != nil {
                    EditorView(model: model).padding(24)
                } else {
                    DeckView(model: model)
                }

                if let notice = model.notice {
                    VStack {
                        Button { model.notice = nil } label: {
                            HStack {
                                Image(systemName: "exclamationmark.circle")
                                Text(notice).lineLimit(3)
                                Image(systemName: "xmark")
                            }
                            .font(.system(size: 13, weight: .medium))
                            .foregroundColor(theme.warning)
                            .padding(.horizontal, 16).padding(.vertical, 10)
                            .consolePanel(tint: theme.warning)
                        }
                        .buttonStyle(.plain)
                        .padding(.top, 36)
                        Spacer()
                    }
                    .frame(maxWidth: 540)
                }
            }
        }
        .ignoresSafeArea()
        .preferredColorScheme(theme.colorScheme)
        .environment(\.colorScheme, theme.colorScheme)
        .environment(\.panoTheme, theme)
        .tint(theme.accent)
    }
}

struct RecordingView: View {
    @Environment(\.panoTheme) private var theme
    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "keyboard").font(.system(size: 34)).foregroundColor(theme.accent)
            Text("Yeni kısayola bas")
                .font(.system(size: 26, weight: .semibold))
                .foregroundColor(theme.text)
            Text("⌘, ⌥ veya ⌃ ile bir tuş ya da tek başına bir F tuşu seç.")
                .foregroundColor(theme.dim)
            KeyCap(key: "esc  Vazgeç")
        }
        .padding(36)
        .consolePanel()
    }
}

struct DeckView: View {
    @Environment(\.panoTheme) private var theme
    @ObservedObject var model: AppModel

    var body: some View {
        GeometryReader { proxy in
            let small = proxy.size.height < 690
            let narrow = proxy.size.width < 900
            let list = model.filtered
            VStack(spacing: small ? 8 : 18) {
                header(width: proxy.size.width)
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
            .padding(.top, small ? 22 : 46)
            .padding(.bottom, small ? 16 : 32)
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
    }

    private func header(width: CGFloat) -> some View {
        let compact = width < 1270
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
                ThemePicker(selection: $model.theme, compact: width < 1280)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            SearchBar(model: model)
                .frame(width: compact ? 250 : 354)

            HStack(spacing: compact ? 8 : 16) {
                TransparencyControl(value: $model.backgroundTransparency, width: width)
                Toggle(isOn: $model.autoCopy) {
                    if !compact { Text("Otomatik kopyala") }
                    else { Image(systemName: "doc.on.doc") }
                }
                .toggleStyle(.switch)
                .controlSize(.small)
                .font(.system(size: 13, weight: .medium))
                .foregroundColor(theme.dim)
                .accessibilityLabel("Otomatik kopyala")
                .help("Başka bir karta geçtiğinde ilk adımı panoya kopyala")
                .disabled(model.confirmDelete)
                IconControl(icon: "xmark", label: "Pano’yu kapat (Esc)") { model.hide() }
            }
            .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .padding(.horizontal, compact ? 24 : 42)
    }

    @ViewBuilder private func navigation(count: Int) -> some View {
        HStack(spacing: 16) {
            if let deleted = model.deleted, !model.confirmDelete {
                Text("“\(deleted.clip.title)” silindi")
                    .foregroundColor(theme.text)
                    .lineLimit(1).truncationMode(.middle)
                HUDButton(title: "Geri al", key: "⌘Z", icon: "arrow.uturn.backward") { model.undoDelete() }
                    .fixedSize()
            } else if count > 1 {
                IconControl(icon: "chevron.left", label: "Önceki kart (←)") { model.move(-1) }
                    .disabled(model.focusIndex == 0)
                Text("\(model.focusIndex + 1) / \(count)")
                    .font(theme.detailFont(13))
                    .foregroundColor(theme.text)
                    .accessibilityLabel("\(count) karttan \(model.focusIndex + 1). kart")
                IconControl(icon: "chevron.right", label: "Sonraki kart (→)") { model.move(1) }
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
                Label("Silinecek karta tıkla", systemImage: "trash")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(theme.danger)
                    .padding(.horizontal, 12)
                HUDButton(title: "Vazgeç", key: "esc", icon: "xmark") { model.confirmDelete = false }
            } else {
                HUDButton(title: "Yeni kart", key: compact ? "" : "⌘N", icon: "plus", primary: model.clips.isEmpty) {
                    model.newClip(fromClipboard: false)
                }
                HUDButton(title: "Panodan ekle", key: compact ? "" : "⌘V", icon: "doc.on.clipboard") {
                    model.newClip(fromClipboard: true)
                }
                if model.focused != nil {
                    Rectangle().fill(theme.dim.opacity(0.23)).frame(width: 1, height: 24)
                        .padding(.horizontal, 6)
                    HUDButton(title: "Düzenle", key: compact ? "" : "⌘E", icon: "pencil") { model.edit() }
                    HUDButton(title: "Sil", key: compact ? "" : "⌘⌫", icon: "trash", tint: theme.danger) {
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
            Text(model.query.isEmpty ? "İlk kartını oluştur" : "Eşleşen kart yok")
                .font(.system(size: 24, weight: .semibold)).foregroundColor(theme.text)
            if model.query.isEmpty {
                Text("Yeni bir kart aç veya panodaki metni ekle.")
                    .foregroundColor(theme.dim)
            } else {
                HUDButton(title: "Aramayı temizle", key: "esc", icon: "xmark") {
                    model.editingSearch = false
                    model.setQuery("")
                }
            }
        }
        .padding(32)
        .consolePanel()
    }
}

private struct TransparencyControl: View {
    @Environment(\.accessibilityReduceTransparency) private var reduced
    @Environment(\.panoTheme) private var theme
    @Binding var value: Double
    let width: CGFloat

    var body: some View {
        HStack(spacing: 7) {
            if width >= 1360 {
                Text("Saydamlık").fixedSize()
            } else {
                Image(systemName: "square.on.square")
            }
            Slider(value: reduced ? .constant(0) : $value, in: 0...100)
                .controlSize(.small)
                .frame(width: width < 940 ? 62 : 82)
                .accessibilityLabel("Arka plan saydamlığı")
                .accessibilityValue("%\(Int(value))")
            Text("%\(reduced ? 0 : Int(value))")
                .monospacedDigit()
                .frame(width: 38, alignment: .trailing)
        }
        .font(.system(size: 12, weight: .medium))
        .foregroundColor(theme.text)
        .padding(.horizontal, 9)
        .frame(height: 34)
        .background(theme.panel, in: RoundedRectangle(cornerRadius: 10))
        .fixedSize()
        .disabled(reduced)
        .help(reduced ? "macOS’te Saydamlığı azalt açık" : "Arka plan saydamlığı · \(theme.name)")
    }
}

private struct SearchBar: View {
    @Environment(\.panoTheme) private var theme
    @ObservedObject var model: AppModel
    @FocusState private var editing: Bool

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "magnifyingglass").foregroundColor(theme.accent)
            if model.editingSearch {
                TextField("Kart veya adım ara", text: Binding(get: { model.query }, set: model.setQuery))
                    .textFieldStyle(.plain)
                    .focused($editing)
                    .onAppear { editing = true }
                    .onChange(of: editing) { focused in if !focused { model.editingSearch = false } }
            } else {
                Text(model.query.isEmpty ? "Kart veya adım ara" : model.query)
                    .foregroundColor(model.query.isEmpty ? theme.dim : theme.text)
                    .lineLimit(1).truncationMode(.head)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            if !model.query.isEmpty {
                Button {
                    model.setQuery("")
                } label: {
                    Image(systemName: "xmark.circle.fill").frame(width: 24, height: 26)
                }.buttonStyle(.plain).accessibilityLabel("Aramayı temizle")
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
    private var theme: Theme { model.theme }

    var body: some View {
        if let hud = model.hud {
            HStack(spacing: 14) {
                ZStack {
                    Circle().stroke(theme.accent.opacity(0.16), lineWidth: 3)
                    Circle().trim(from: 0, to: CGFloat(hud.index + 1) / CGFloat(hud.count))
                        .stroke(theme.accent, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                    Image(systemName: "checkmark")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(theme.accent)
                }
                .frame(width: 30, height: 30)
                .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 3) {
                    Text("\(hud.title) · \(hud.label)")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(theme.text)
                        .lineLimit(1)
                    Text(hud.hint)
                        .font(.system(size: 12))
                        .foregroundColor(theme.dim)
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
                if hud.count > 1 {
                    Text("\(hud.index + 1)/\(hud.count)")
                        .font(.system(size: 17, weight: .semibold).monospacedDigit())
                        .foregroundColor(theme.accent)
                }
            }
            .padding(.horizontal, 18)
            .frame(width: 370, height: 62)
            .consolePanel()
            .padding(8)
            .preferredColorScheme(theme.colorScheme)
            .environment(\.colorScheme, theme.colorScheme)
            .environment(\.panoTheme, theme)
        }
    }
}

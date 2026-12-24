import SwiftUI

private enum EditorField: Hashable {
    case title, label(UUID), value(UUID)
}

struct EditorView: View {
    @Environment(\.panoLanguage) private var ui
    @Environment(\.panoTheme) private var theme
    @ObservedObject var model: AppModel
    @FocusState private var focus: EditorField?
    @State private var stepsHeight: CGFloat = 400
    @State private var addedStep: UUID?

    private var title: Binding<String> {
        Binding(get: { model.draft?.title ?? "" }, set: { model.draft?.title = $0 })
    }

    private var isNew: Bool {
        !model.clips.contains { $0.id == model.draft?.id }
    }

    var body: some View {
        let steps = model.draft?.steps ?? []
        let hasValue = steps.contains { !$0.value.trimmingCharacters(in: .newlines).isEmpty }
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 10) {
                Image(systemName: isNew ? "plus.square.on.square" : "square.and.pencil")
                    .foregroundColor(theme.accent)
                Text(isNew ? ui("Yeni kart", "New card") : ui("Kartı düzenle", "Edit card"))
                    .foregroundColor(theme.text)
                Spacer()
                Text(ui.steps(steps.count).uppercased())
                    .font(.system(size: 11, weight: .semibold, design: .monospaced))
                    .tracking(1.5)
                    .foregroundColor(theme.accent)
            }
            .font(.system(size: 22, weight: .semibold, design: theme.titleDesign))
            VStack(alignment: .leading, spacing: 7) {
                Text(ui("Kart adı", "Card name"))
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(theme.dim)
                TextField(ui("Örn. Canlı sunucu", "e.g. Production server"), text: title)
                    .textFieldStyle(.plain)
                    .font(.system(size: 17, weight: .medium))
                    .focused($focus, equals: .title)
                    .accessibilityLabel(ui("Kart adı", "Card name"))
                    .padding(.horizontal, 12)
                    .frame(height: 42)
                    .editorInput(theme, active: focus == .title)
            }
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(spacing: 10) {
                        ForEach(Array(steps.enumerated()), id: \.element.id) { i, step in
                            StepEditor(model: model, step: model.binding(for: step.id),
                                       number: i + 1, focus: $focus)
                                .id(step.id)
                        }
                    }
                    .background(GeometryReader { geometry in
                        Color.clear
                            .onAppear { stepsHeight = geometry.size.height }
                            .onChange(of: geometry.size.height) { stepsHeight = $0 }
                    })
                }
                .frame(maxHeight: min(stepsHeight, 400))
                .onReceive(model.editorTab) { backwards in
                    let fields: [EditorField] = [.title] + steps.flatMap { [.label($0.id), .value($0.id)] }
                    let current = focus.flatMap { fields.firstIndex(of: $0) } ?? (backwards ? 0 : -1)
                    let next = fields[(current + (backwards ? -1 : 1) + fields.count) % fields.count]
                    switch next {
                    case .label(let id), .value(let id): proxy.scrollTo(id)
                    case .title: break
                    }
                    focus = next
                }
                .onChange(of: addedStep) { id in
                    guard let id else { return }
                    proxy.scrollTo(id, anchor: .bottom)
                    focus = .label(id)
                }
            }
            HStack(spacing: 8) {
                Image(systemName: hasValue ? "arrow.down" : "info.circle")
                    .foregroundColor(theme.accent)
                if steps.isEmpty {
                    Text(ui("Kartı kaydetmek için bir adım ekle.", "Add a step to save this card."))
                } else if !hasValue {
                    Text(ui("Kartı kaydetmek için en az bir değer gir.", "Enter at least one value to save this card."))
                } else if steps.count == 1 {
                    Text(ui("Sırayla kopyalamak için bir adım daha ekle.", "Add another step to copy in sequence."))
                } else {
                    Text(ui("Her ⌘V sonraki değeri hazırlar. Otomatik geçiş için Erişilebilirlik izni gerekir.", "Each ⌘V prepares the next value. Auto-advance requires Accessibility permission."))
                }
            }
            .font(.system(size: 12))
            .foregroundColor(theme.dim)
            HStack(spacing: 10) {
                HUDButton(title: ui("Adım ekle", "Add step"), key: "", icon: "plus") {
                    let step = Step()
                    model.draft?.steps.append(step)
                    addedStep = step.id
                }
                Spacer()
                HUDButton(title: ui("Vazgeç", "Cancel"), key: "esc", icon: "xmark") { model.cancelEdit() }
                HUDButton(title: ui("Kaydet", "Save"), key: "⌘↩", icon: "checkmark", primary: true) { model.saveDraft() }
                    .disabled(!hasValue)
            }
        }
        .padding(24)
        .frame(maxWidth: 680)
        .consolePanel()
        .onAppear { focus = .title }
    }
}

private struct StepEditor: View {
    @Environment(\.panoLanguage) private var ui
    @Environment(\.panoTheme) private var theme
    @ObservedObject var model: AppModel
    @Binding var step: Step
    let number: Int
    @FocusState.Binding var focus: EditorField?
    @State private var revealed = false

    private let labelWidth: CGFloat = 168
    private var concealed: Bool { step.secret && !revealed }

    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 12) {
                HStack(spacing: 10) {
                    Text(String(format: "%02d", number))
                        .font(.system(size: 12, weight: .bold, design: .monospaced))
                        .foregroundColor(theme.accent)
                    Text(ui("Etiket", "Label"))
                }
                .frame(width: labelWidth, alignment: .leading)
                Text(ui("Değer", "Value"))
                Spacer()
                if Parser.canSplit(step.value) {
                    Button(ui("Satırlara böl", "Split by line")) { model.splitStep(step.id) }
                        .buttonStyle(.plain)
                        .foregroundColor(theme.warning)
                }
                Toggle(ui("Gizli", "Hidden"), isOn: $step.secret)
                    .toggleStyle(.checkbox)
                    .onChange(of: step.secret) { _ in revealed = false }
                Button {
                    let id = step.id
                    model.draft?.steps.removeAll { $0.id == id }
                } label: {
                    Image(systemName: "trash")
                        .foregroundColor(theme.danger)
                        .frame(width: 26, height: 26)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help(ui("Adımı sil", "Delete step"))
                .accessibilityLabel(ui("\(number). adımı sil", "Delete step \(number)"))
            }
            .font(.system(size: 12, weight: .medium))
            .foregroundColor(theme.dim)
            HStack(alignment: .top, spacing: 12) {
                TextField(ui("Örn. Kullanıcı adı", "e.g. Username"), text: $step.label)
                    .textFieldStyle(.plain)
                    .focused($focus, equals: .label(step.id))
                    .accessibilityLabel(ui("\(number). adım etiketi", "Step \(number) label"))
                    .padding(.horizontal, 10)
                    .frame(width: labelWidth, height: 36)
                    .editorInput(theme, active: focus == .label(step.id))
                valueField
            }
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 12).fill(theme.accent.opacity(0.055)))
    }

    private var valueField: some View {
        HStack(spacing: 0) {
            if concealed {
                SecureField(ui("Gizli değer", "Hidden value"), text: $step.value)
                    .textFieldStyle(.plain)
                    .focused($focus, equals: .value(step.id))
                    .accessibilityLabel(ui("\(number). adım gizli değeri", "Hidden value for step \(number)"))
                    .padding(.leading, 10)
                    .frame(height: 36)
            } else {
                TextEditor(text: $step.value)
                    .scrollContentBackground(.hidden)
                    .autocorrectionDisabled()
                    .focused($focus, equals: .value(step.id))
                    .accessibilityLabel(ui("\(number). adım değeri", "Step \(number) value"))
                    .frame(height: step.value.contains("\n") ? 84 : 20)
                    .overlay(alignment: .leading) {
                        if step.value.isEmpty {
                            Text(ui("Yaz veya yapıştır", "Type or paste"))
                                .foregroundColor(theme.dim)
                                .padding(.leading, 5)
                                .allowsHitTesting(false)
                                .accessibilityHidden(true)
                        }
                    }
                    .padding(.vertical, 8)
                    .padding(.horizontal, 5)
            }
            if step.secret {
                Button {
                    if concealed { reveal() } else { revealed = false }
                } label: {
                    Image(systemName: concealed ? "eye" : "eye.slash")
                        .foregroundColor(theme.accent)
                        .frame(width: 34, height: 34)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help(concealed ? ui("Değeri göster", "Show value") : ui("Değeri gizle", "Hide value"))
                .accessibilityLabel(concealed ? ui("Değeri göster", "Show value") : ui("Değeri gizle", "Hide value"))
            }
        }
        .font(.system(size: 13, design: .monospaced))
        .editorInput(theme, active: focus == .value(step.id))
    }

    private func reveal() {
        revealed = true
        focus = .value(step.id)
    }
}

private extension View {
    func editorInput(_ theme: Theme, active: Bool) -> some View {
        let border = RoundedRectangle(cornerRadius: 8)
        return foregroundColor(theme.text)
            .background(border.fill(theme == .minimal ? .white : Color.black.opacity(0.25)))
            .overlay(border.strokeBorder(theme.accent.opacity(active ? 0.85 : 0.18)).allowsHitTesting(false))
    }
}

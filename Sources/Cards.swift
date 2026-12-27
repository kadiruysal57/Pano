import SwiftUI

struct CardDeck: View {
    @ObservedObject var model: AppModel
    let clips: [Clip]

    var body: some View {
        GeometryReader { proxy in
            let width = min(426, max(360, proxy.size.width * 0.4))
            let height = min(402, proxy.size.height)
            let rows = height >= 398 ? 3 : height >= 326 ? 2 : 1
            let sideSpace = (proxy.size.width - width) / 2
            let sideWidth = max(220, min(width, (sideSpace - 36) / 0.78))
            let stride = min((width + sideSpace) / 2, width * 0.9 + 36)
            let focus = model.focusIndex
            let start = max(0, focus - 2)
            let end = min(clips.count, focus + 3)
            ZStack {
                ForEach(Array(clips[start..<end].enumerated()), id: \.element.id) { relative, clip in
                    let index = start + relative
                    let offset = CGFloat(index) - model.position
                    CardView(model: model, clip: clip, number: index + 1,
                             focused: index == focus, rows: rows)
                        .frame(height: min(height, 201 + CGFloat(min(rows, clip.steps.count)) * 67))
                        .contentShape(RoundedRectangle(cornerRadius: 20))
                        .onTapGesture { model.tapCard(clip) }
                        .modifier(CardPlacement(offset: offset, stride: stride, width: width, sideWidth: sideWidth))
                        .allowsHitTesting(abs(offset) < 1.5)
                        .accessibilityHidden(abs(offset) >= 1.5)
                }
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
    }
}

private struct CardPlacement: ViewModifier, Animatable {
    @Environment(\.panoTheme) private var theme
    var offset: CGFloat
    let stride: CGFloat
    let width: CGFloat
    let sideWidth: CGFloat

    var animatableData: CGFloat {
        get { offset }
        set { offset = newValue }
    }

    func body(content: Content) -> some View {
        let distance = min(abs(offset), 2)
        let depth = min(distance, 1)
        return content
            .frame(width: width - (width - sideWidth) * depth)
            .scaleEffect(1 - distance * 0.22)
            .opacity(1 - Double(distance) * 0.5 + Double(1 - abs(distance - 1)) * (theme == .jarvis ? 0.16 : 0.35))
            .offset(x: offset * stride)
            .zIndex(2 - Double(distance))
    }
}

private struct CardView: View {
    @Environment(\.panoLanguage) private var ui
    @Environment(\.panoTheme) private var theme
    @ObservedObject var model: AppModel
    let clip: Clip
    let number: Int
    let focused: Bool
    let rows: Int
    @State private var page = 0
    @State private var hovering = false
    @State private var actionHover = false

    private var deleting: Bool { model.confirmDelete }
    private var copied: Bool { model.copiedID == clip.id }
    private var tint: Color { deleting ? theme.danger : theme.accent }
    private var lastPage: Int { max(clip.steps.count - 1, 0) / rows }
    private var first: Int { min(page, lastPage) * rows }

    var body: some View {
        VStack(alignment: .leading, spacing: rows == 1 ? 10 : 16) {
            heading
            VStack(spacing: 8) {
                ForEach(Array(clip.steps[first..<min(first + rows, clip.steps.count)].enumerated()),
                        id: \.element.id) { offset, step in
                    let index = first + offset
                    StepRow(adding: model.collecting, step: step, number: index + 1, tint: tint, enabled: focused && !deleting,
                            startQueue: index == 0 && clip.steps.count > 1 ? { model.tapCard(clip) } : nil,
                            copyOnly: { model.copyOnly(step, of: clip) })
                }
            }
            Spacer(minLength: 0)
            if focused {
                action
            } else {
                Label(deleting ? ui("Kartı sil", "Delete card") : ui("Kartı seç", "Select card"), systemImage: deleting ? "trash" : "arrow.up.forward")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundColor(hovering || deleting ? tint : theme.dim)
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .background(tint.opacity(hovering ? 0.16 : 0.05), in: RoundedRectangle(cornerRadius: 11))
            }
        }
        .padding(rows == 1 ? 16 : 22)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background { cardSurface }
        .overlay(alignment: .top) {
            if theme == .jarvis && focused {
                Capsule().fill(tint).frame(width: 72, height: 3)
                    .shadow(color: tint, radius: 6)
                    .allowsHitTesting(false)
            }
        }
        .onHover { hovering = $0 }
        .onChange(of: focused) { _ in page = 0 }
        .onChange(of: rows) { _ in page = 0 }
        .accessibilityAction(named: Text(deleting ? ui("Kartı sil", "Delete card") : focused ? ui("Kartı kopyala", "Copy card") : ui("Kartı seç", "Select card"))) {
            model.tapCard(clip)
        }
    }

    private var cardSurface: some View {
        let shape = RoundedRectangle(cornerRadius: theme == .jarvis ? 22 : 16, style: .continuous)
        return shape.fill(theme.panel)
            .overlay {
                if theme == .minimal {
                    shape.strokeBorder(tint.opacity(deleting ? 0.8 : hovering ? 0.3 : 0.1))
                } else {
                    shape.fill(LinearGradient(colors: [tint.opacity(0.13), tint.opacity(0.025), .clear],
                                              startPoint: .topLeading, endPoint: .bottomTrailing))
                    shape.strokeBorder(LinearGradient(colors: [tint.opacity(0.8), tint.opacity(0.26), tint.opacity(0.65)],
                                                       startPoint: .topLeading, endPoint: .bottomTrailing),
                                       lineWidth: hovering || focused ? 1.4 : 1)
                }
            }
            .shadow(color: tint.opacity(focused && theme == .jarvis ? 0.18 : 0), radius: 34)
            .shadow(color: .black.opacity(theme == .minimal ? 0.10 : 0.5), radius: 16, y: 10)
    }

    private var heading: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 8) {
                if theme == .minimal {
                    Text(ui("Kart \(number)", "Card \(number)")).foregroundColor(theme.dim)
                } else {
                    Image(systemName: theme == .jarvis ? "square.stack.3d.up" : "sun.horizon")
                    Text(String(format: ui("KART %02d", "CARD %02d"), number)).tracking(1.2)
                }
                Spacer()
                if lastPage > 0 && focused && !deleting {
                    pageButton(icon: "chevron.left", label: ui("Önceki adımlar", "Previous steps"), delta: -1)
                    Text("\(first + 1)–\(min(first + rows, clip.steps.count)) / \(clip.steps.count)")
                    pageButton(icon: "chevron.right", label: ui("Sonraki adımlar", "Next steps"), delta: 1)
                } else {
                    Text(ui.steps(clip.steps.count))
                        .foregroundColor(theme.dim)
                }
            }
            .font(theme.detailFont(12))
            .foregroundColor(tint)
            .frame(height: 24)
            Text(clip.title)
                .font(.system(size: 26, weight: .semibold, design: theme.titleDesign))
                .foregroundColor(theme.text)
                .lineLimit(1)
                .truncationMode(.middle)
                .help(clip.title)
        }
    }

    private func pageButton(icon: String, label: String, delta: Int) -> some View {
        let target = min(page, lastPage) + delta
        return Button {
            if (0...lastPage).contains(target) { page = target }
        } label: {
            Image(systemName: icon)
                .frame(width: 30, height: 26)
                .background(tint.opacity(0.09), in: RoundedRectangle(cornerRadius: 6))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .opacity((0...lastPage).contains(target) ? 1 : 0.3)
        .help(label)
        .accessibilityLabel(label)
    }

    private var action: some View {
        let many = clip.steps.count > 1
        let title = deleting ? ui("Kartı sil", "Delete card") : model.collecting ? ui("Sıraya ekle", "Add to queue") : copied ? (many ? ui("İlk adım kopyalandı", "First step copied") : ui("Kopyalandı", "Copied"))
            : (many ? ui("Sırayla kopyala", "Copy in sequence") : ui("Kopyala", "Copy"))
        return Button { model.tapCard(clip) } label: {
            HStack(spacing: 9) {
                Image(systemName: deleting ? "trash" : model.collecting ? "plus" : copied ? "checkmark.circle.fill" : "doc.on.doc")
                Text(title)
                KeyCap(key: "↵")
            }
            .foregroundColor(theme.panel)
            .font(.system(size: 15, weight: .semibold))
            .frame(maxWidth: .infinity)
            .frame(height: 44)
            .background {
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .fill(LinearGradient(colors: [tint, tint.opacity(theme == .minimal ? 1 : 0.84)], startPoint: .leading, endPoint: .trailing))
                    .brightness(actionHover ? 0.11 : 0)
                    .shadow(color: tint.opacity(theme == .jarvis ? 0.22 : 0), radius: 10, y: 3)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { actionHover = $0 }
    }
}

private struct StepRow: View {
    @Environment(\.panoLanguage) private var ui
    @Environment(\.panoTheme) private var theme
    let adding: Bool
    let step: Step
    let number: Int
    let tint: Color
    let enabled: Bool
    let startQueue: (() -> Void)?
    let copyOnly: () -> Void
    @State private var hovering = false

    private var preview: String {
        if step.secret { return "••••••••••" }
        return step.value.components(separatedBy: .newlines).first ?? ""
    }

    var body: some View {
        let hint = adding ? ui("Bu adımı sıraya ekle", "Add this step to the queue") : startQueue == nil ? ui("Yalnızca bu adımı kopyala", "Copy only this step") : ui("İlk adımdan başlayarak sırayla kopyala", "Copy in sequence from the first step")
        HStack(spacing: 0) {
            Button(action: adding ? copyOnly : (startQueue ?? copyOnly)) {
                value
                    .padding(.leading, theme == .minimal ? 6 : 15)
                    .frame(height: 59)
                    .contentShape(Rectangle())
            }
            .help(enabled ? hint : "")
            .accessibilityHint(hint)

            if enabled {
                Button(action: copyOnly) {
                    HStack(spacing: 8) {
                        if hovering && number <= 9 { KeyCap(key: "⌘\(number)").foregroundColor(tint) }
                        Image(systemName: adding ? "plus" : "doc.on.doc")
                            .foregroundColor(hovering ? tint : theme.dim)
                    }
                    .padding(.horizontal, 15)
                    .frame(height: 59)
                    .contentShape(Rectangle())
                }
                .help(adding ? hint : ui("Yalnızca bu adımı kopyala", "Copy only this step"))
                .accessibilityLabel(adding ? hint : ui("Yalnızca \(number). adımı kopyala", "Copy only step \(number)"))
            }
        }
        .buttonStyle(.plain)
        .background {
            if theme == .minimal {
                RoundedRectangle(cornerRadius: 8).fill(tint.opacity(hovering && enabled ? 0.06 : 0))
                    .overlay(alignment: .bottom) {
                        Rectangle().fill(theme.dim.opacity(0.17)).frame(height: 1)
                    }
            } else {
                let shape = RoundedRectangle(cornerRadius: 11)
                shape.fill(tint.opacity(hovering && enabled ? 0.16 : 0.065))
                    .overlay(shape.strokeBorder(tint.opacity(hovering && enabled ? 0.48 : 0.08)))
            }
        }
        .allowsHitTesting(enabled)
        .accessibilityHidden(!enabled)
        .onHover { hovering = $0 }
    }

    private var value: some View {
        HStack(spacing: 13) {
            if theme != .minimal {
                Text(String(format: "%02d", number))
                    .font(theme.detailFont(12))
                    .foregroundColor(tint)
                Rectangle().fill(tint.opacity(0.2)).frame(width: 1, height: 26)
            }
            VStack(alignment: .leading, spacing: 4) {
                if !step.label.isEmpty {
                    Text(step.label)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(theme.dim)
                }
                HStack(spacing: 6) {
                    if step.secret {
                        Image(systemName: "lock.fill").font(.system(size: 11)).foregroundColor(theme.warning)
                    }
                    Text(preview)
                        .font(.system(size: 14, weight: .medium, design: theme == .minimal ? .default : .monospaced))
                        .foregroundColor(theme.text)
                        .truncationMode(.middle)
                }
            }
            .lineLimit(1)
            Spacer(minLength: 0)
            if !adding && enabled && hovering && startQueue != nil {
                Image(systemName: "arrow.down").foregroundColor(tint)
            }
        }
    }
}

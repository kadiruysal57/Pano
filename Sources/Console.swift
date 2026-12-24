import SwiftUI

extension View {
    func consolePanel(tint: Color? = nil) -> some View {
        modifier(ConsolePanel(tint: tint))
    }
}

private struct ConsolePanel: ViewModifier {
    @Environment(\.panoTheme) private var theme
    let tint: Color?

    func body(content: Content) -> some View {
        let tint = tint ?? theme.accent
        let shape = RoundedRectangle(cornerRadius: theme == .minimal ? 14 : 20, style: .continuous)
        return content.background {
            shape.fill(theme.panel)
                .overlay(shape.fill(LinearGradient(colors: [tint.opacity(theme == .minimal ? 0 : 0.09), .clear],
                                                  startPoint: .topLeading, endPoint: .bottomTrailing)))
                .shadow(color: .black.opacity(theme == .minimal ? 0.10 : 0.48), radius: 22, y: 12)
        }
        .overlay(shape.strokeBorder(tint.opacity(theme == .minimal ? 0.12 : 0.32)).allowsHitTesting(false))
    }
}

struct KeyCap: View {
    let key: String

    var body: some View {
        Text(key).font(.system(size: 11, weight: .medium))
            .padding(.horizontal, 5)
            .frame(minWidth: 21, minHeight: 20)
            .background(.primary.opacity(0.07), in: RoundedRectangle(cornerRadius: 5))
            .accessibilityHidden(true)
    }
}

struct HUDButton: View {
    @Environment(\.panoTheme) private var theme
    let title: String
    let key: String
    let icon: String
    var tint: Color? = nil
    var primary = false
    let action: () -> Void
    @State private var hovering = false
    @Environment(\.isEnabled) private var enabled

    var body: some View {
        let tint = tint ?? theme.accent
        return Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: icon)
                    .foregroundColor(primary ? theme.panel : tint)
                if !title.isEmpty { Text(title) }
                if !key.isEmpty {
                    KeyCap(key: key).foregroundColor(primary ? theme.panel : theme.dim)
                }
            }
            .font(.system(size: 13, weight: .semibold))
            .foregroundColor(primary ? theme.panel : theme.text)
            .padding(.horizontal, 13)
            .frame(height: 38)
            .background {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(primary ? tint : tint.opacity(hovering ? 0.18 : 0.055))
                    .brightness(primary && hovering ? 0.12 : 0)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .opacity(enabled ? 1 : 0.45)
        .onHover { hovering = $0 }
    }
}

struct IconControl: View {
    @Environment(\.panoTheme) private var theme
    let icon: String
    let label: String
    var tint: Color? = nil
    let action: () -> Void
    @Environment(\.isEnabled) private var enabled
    @State private var hovering = false

    var body: some View {
        let tint = tint ?? theme.dim
        return Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(hovering ? theme.text : tint)
                .frame(width: 32, height: 32)
                .background(tint.opacity(hovering ? 0.19 : 0.065), in: Circle())
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .opacity(enabled ? 1 : 0.3)
        .accessibilityLabel(label)
        .help(label)
        .onHover { hovering = $0 }
    }
}

// MARK: - Arka plan

private struct DesktopBlur: NSViewRepresentable {
    let opacity: Double

    func makeNSView(context: Context) -> NSView {
        let container = NSView()
        let view = NSVisualEffectView()
        view.blendingMode = .behindWindow
        view.material = .sidebar
        view.state = .active
        // SwiftUI kapsayıcıyı yönetirken yalnızca cam katmanının yoğunluğunu azalt.
        view.alphaValue = opacity
        view.frame = container.bounds
        view.autoresizingMask = [.width, .height]
        container.addSubview(view)
        return container
    }

    func updateNSView(_ view: NSView, context: Context) {
        view.subviews.first?.alphaValue = opacity
    }
}

struct ConsoleBackground: View {
    @Environment(\.panoTheme) private var theme
    var tint: Color
    var deckVisible: Bool
    let transparency: Double
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    private var opacity: Double { reduceTransparency ? 1 : 1 - transparency / 100 }

    var body: some View {
        Group {
            switch theme {
            case .jarvis: jarvis
            case .minimal: Color(red: 0.946, green: 0.95, blue: 0.958).opacity(opacity)
            case .amber: AmberLandscape().opacity(opacity)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private var jarvis: some View {
        GeometryReader { proxy in
            let diameter = min(proxy.size.width * 0.94, proxy.size.height * 0.84, 810)
            ZStack {
                let navy = Color(red: 0.012, green: 0.029, blue: 0.062)
                if opacity == 1 {
                    navy
                } else {
                    DesktopBlur(opacity: opacity)
                        .frame(width: proxy.size.width, height: proxy.size.height)
                    let shade = pow(opacity, 3)
                    LinearGradient(colors: [navy.opacity(opacity), navy.opacity(shade), navy.opacity(shade), navy.opacity(opacity * opacity)],
                                   startPoint: .top, endPoint: .bottom)
                }
                RadialGradient(colors: [tint.opacity(0.12), tint.opacity(0.035), .clear],
                               center: .center, startRadius: 0, endRadius: diameter * 0.88)
                grid
                dial
                    .frame(width: diameter, height: diameter)
                    .offset(y: deckVisible ? -25 : 0)
            }
        }
    }

    private var grid: some View {
        Canvas { context, size in
            let pitch: CGFloat = 46
            var lines = Path()
            var marks = Path()
            let x0 = (size.width / 2).truncatingRemainder(dividingBy: pitch)
            let y0 = (size.height / 2).truncatingRemainder(dividingBy: pitch)
            for x in stride(from: x0, to: size.width, by: pitch) {
                lines.move(to: CGPoint(x: x, y: 0))
                lines.addLine(to: CGPoint(x: x, y: size.height))
                for y in stride(from: y0, to: size.height, by: pitch * 2) {
                    marks.move(to: CGPoint(x: x - 1.5, y: y))
                    marks.addLine(to: CGPoint(x: x + 1.5, y: y))
                    marks.move(to: CGPoint(x: x, y: y - 1.5))
                    marks.addLine(to: CGPoint(x: x, y: y + 1.5))
                }
            }
            for y in stride(from: y0, to: size.height, by: pitch) {
                lines.move(to: CGPoint(x: 0, y: y))
                lines.addLine(to: CGPoint(x: size.width, y: y))
            }
            context.stroke(lines, with: .color(tint.opacity(0.042)), lineWidth: 0.6)
            context.stroke(marks, with: .color(tint.opacity(0.13)), lineWidth: 0.7)
        }
    }

    private var dial: some View {
        ZStack {
            Canvas { context, size in
                let r = size.width / 2
                context.translateBy(x: r, y: r)
                func arc(_ scale: CGFloat, _ start: Double, _ length: Double, _ width: CGFloat, _ alpha: Double) {
                    var path = Path()
                    path.addArc(center: .zero, radius: r * scale, startAngle: .degrees(start),
                                endAngle: .degrees(start + length), clockwise: false)
                    context.stroke(path, with: .color(tint.opacity(alpha)), lineWidth: width)
                }
                for radius in [0.64, 0.78, 0.91, 0.995] {
                    arc(radius, 0, 360, 0.7, 0.16)
                }
                for i in 0..<12 {
                    let a = Double(i) * 30
                    arc(0.83, a + 1, 28, 1.3, 0.21)
                    arc(0.84, a + 1, 7, 3, 0.28)
                    arc(0.97, a - 1, 2, 2, 0.45)
                }
                for i in 0..<240 {
                    let major = i.isMultiple(of: 10)
                    var line = Path()
                    line.move(to: CGPoint(x: r * 0.91, y: 0))
                    line.addLine(to: CGPoint(x: r * 0.91 + (major ? 12 : 4), y: 0))
                    context.stroke(line, with: .color(tint.opacity(major ? 0.58 : 0.24)), lineWidth: 1)
                    context.rotate(by: .degrees(1.5))
                }
            }
            // Yalnızca ince dış yaylar döner. Izgara ve kadran sabit kalır.
            TimelineView(.animation(minimumInterval: 1.0 / 20, paused: reduceMotion)) { time in
                let angle = reduceMotion ? 0 : time.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 120) * 3
                Canvas { context, size in
                    let r = size.width / 2
                    context.translateBy(x: r, y: r)
                    for i in 0..<4 {
                        let start = angle + Double(i) * 90
                        var arc = Path()
                        arc.addArc(center: .zero, radius: r * 0.88, startAngle: .degrees(start),
                                   endAngle: .degrees(start + 24), clockwise: false)
                        context.stroke(arc, with: .color(tint.opacity(0.67)), lineWidth: 2)
                        context.stroke(arc, with: .color(tint.opacity(0.09)), lineWidth: 7)
                        let a = start * .pi / 180
                        let dot = CGRect(x: r * 0.88 * cos(a) - 2, y: r * 0.88 * sin(a) - 2, width: 4, height: 4)
                        context.fill(Path(ellipseIn: dot), with: .color(tint))
                    }
                }
            }
        }
    }
}

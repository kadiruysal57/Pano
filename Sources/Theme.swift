import SwiftUI

private struct ThemeKey: EnvironmentKey {
    static let defaultValue = Theme.jarvis
}

extension EnvironmentValues {
    var panoTheme: Theme {
        get { self[ThemeKey.self] }
        set { self[ThemeKey.self] = newValue }
    }
}

extension Theme {
    var symbol: String {
        switch self {
        case .jarvis: return "scope"
        case .minimal: return "circle.lefthalf.filled"
        case .amber: return "sun.horizon.fill"
        }
    }

    var colorScheme: ColorScheme { self == .minimal ? .light : .dark }

    var accent: Color {
        switch self {
        case .jarvis: return Color(red: 0.31, green: 0.9, blue: 1)
        case .minimal: return Color(white: 0.11)
        case .amber: return Color(red: 1, green: 0.76, blue: 0.46)
        }
    }

    var panel: Color {
        switch self {
        case .jarvis: return Color(red: 0.026, green: 0.066, blue: 0.115)
        case .minimal: return .white
        case .amber: return Color(red: 0.134, green: 0.091, blue: 0.088)
        }
    }

    var text: Color {
        switch self {
        case .jarvis: return Color(red: 0.93, green: 0.98, blue: 1)
        case .minimal: return Color(white: 0.09)
        case .amber: return Color(red: 1, green: 0.96, blue: 0.88)
        }
    }

    var dim: Color {
        switch self {
        case .jarvis: return Color(red: 0.62, green: 0.74, blue: 0.82)
        case .minimal: return Color(white: 0.34)
        case .amber: return Color(red: 0.85, green: 0.75, blue: 0.67)
        }
    }

    var danger: Color {
        self == .minimal ? Color(red: 0.72, green: 0.11, blue: 0.13) : Color(red: 1, green: 0.43, blue: 0.48)
    }

    var warning: Color {
        self == .minimal ? Color(red: 0.55, green: 0.32, blue: 0.08) : Color(red: 1, green: 0.78, blue: 0.42)
    }

    var titleDesign: Font.Design {
        switch self {
        case .jarvis: return .rounded
        case .minimal: return .default
        case .amber: return .serif
        }
    }

    func detailFont(_ size: CGFloat) -> Font {
        .system(size: size, weight: .medium, design: self == .jarvis ? .monospaced : .default)
    }
}

struct ThemePicker: View {
    @Binding var selection: Theme
    let compact: Bool
    @State private var hovered: Theme?

    var body: some View {
        HStack(spacing: 2) {
            ForEach(Theme.allCases, id: \.self) { option in
                let selected = option == selection
                Button { selection = option } label: {
                    HStack(spacing: 6) {
                        Image(systemName: option.symbol)
                            .frame(width: 16)
                        if !compact { Text(option.name) }
                    }
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(selected ? selection.panel : selection.dim)
                    .padding(.horizontal, compact ? 8 : 10)
                    .frame(height: 30)
                    .background(selection.accent.opacity(selected ? 1 : hovered == option ? 0.12 : 0),
                                in: RoundedRectangle(cornerRadius: 8))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .onHover { inside in
                    if inside { hovered = option }
                    else if hovered == option { hovered = nil }
                }
                .help("\(option.name) teması")
                .accessibilityLabel("\(option.name) teması")
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        .padding(3)
        .fixedSize()
        .background(selection.panel, in: RoundedRectangle(cornerRadius: 11))
        .overlay(RoundedRectangle(cornerRadius: 11).strokeBorder(selection.accent.opacity(0.16)).allowsHitTesting(false))
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Tema")
    }
}

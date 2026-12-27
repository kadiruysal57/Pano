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

private struct SettingsChoice<Option: Hashable>: View {
    @Environment(\.panoTheme) private var theme
    @Binding var selection: Option
    let options: [Option]
    let title: (Option) -> String
    var icon: ((Option) -> String)? = nil
    @State private var hovered: Option?

    var body: some View {
        HStack(spacing: 2) {
            ForEach(options, id: \.self) { option in
                let selected = option == selection
                Button { selection = option } label: {
                    HStack(spacing: 6) {
                        if let icon { Image(systemName: icon(option)) }
                        Text(title(option))
                    }
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(selected ? theme.panel : theme.dim)
                    .frame(maxWidth: .infinity, minHeight: 30)
                    .background(theme.accent.opacity(selected ? 1 : hovered == option ? 0.12 : 0),
                                in: RoundedRectangle(cornerRadius: 8))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .onHover { inside in
                    if inside { hovered = option }
                    else if hovered == option { hovered = nil }
                }
                .accessibilityLabel(title(option))
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        .padding(3)
        .background(theme.panel, in: RoundedRectangle(cornerRadius: 11))
        .overlay(RoundedRectangle(cornerRadius: 11).strokeBorder(theme.accent.opacity(0.16)).allowsHitTesting(false))
    }
}

struct SettingsPanel: View {
    @ObservedObject var model: AppModel
    @Environment(\.panoTheme) private var theme
    @Environment(\.panoLanguage) private var ui
    @Environment(\.accessibilityReduceTransparency) private var reduced

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack {
                Label(ui("Ayarlar", "Settings"), systemImage: "gearshape")
                    .font(.system(size: 19, weight: .semibold, design: theme.titleDesign))
                Spacer()
                IconControl(icon: "xmark", label: ui("Ayarları kapat", "Close settings")) {
                    model.settingsOpen = false
                }
            }
            SettingsChoice(selection: $model.settingsTab, options: AppModel.SettingsTab.allCases,
                           title: {
                               switch $0 {
                               case .general: return ui("Genel", "General")
                               case .permissions: return ui("İzinler", "Permissions")
                               case .maintenance: return ui("Uygulama", "App")
                               }
                           })
            switch model.settingsTab {
            case .general: generalSettings
            case .permissions: PermissionsView(model: model)
            case .maintenance: MaintenanceView(model: model)
            }
        }
        .font(.system(size: 13, weight: .medium))
        .foregroundColor(theme.text)
        .padding(20)
        .frame(width: 354)
        .consolePanel()
        .contentShape(Rectangle())
    }

    private var generalSettings: some View {
        Group {
            VStack(alignment: .leading, spacing: 8) {
                Text(ui("Dil", "Language"))
                SettingsChoice(selection: $model.language, options: AppLanguage.allCases, title: { choice in
                    switch choice {
                    case .system: return ui("Sistem", "System")
                    case .turkish: return "Türkçe"
                    case .english: return "English"
                    }
                })
            }
            VStack(alignment: .leading, spacing: 8) {
                Text(ui("Tema", "Theme"))
                SettingsChoice(selection: $model.theme, options: Theme.allCases,
                               title: { $0.name(ui) }, icon: { $0.symbol })
            }
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(ui("Arka plan saydamlığı", "Background transparency"))
                    Spacer()
                    let percent = Int(reduced ? 0 : model.backgroundTransparency)
                    Text(ui("%\(percent)", "\(percent)%"))
                        .monospacedDigit()
                        .foregroundColor(theme.accent)
                }
                Slider(value: reduced ? .constant(0) : $model.backgroundTransparency, in: 0...100)
                    .accessibilityLabel(ui("Arka plan saydamlığı", "Background transparency"))
                    .disabled(reduced)
                if reduced {
                    Text(ui("macOS’te Saydamlığı azalt açık.", "Reduce Transparency is enabled in macOS."))
                        .font(.caption).foregroundColor(theme.dim)
                }
            }
            Divider()
            Toggle(isOn: $model.autoCopy) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(ui("Otomatik kopyala", "Auto-copy"))
                    Text(ui("Kart değiştirince ilk adımı kopyala.", "Copy the first step when switching cards."))
                        .font(.system(size: 12)).foregroundColor(theme.dim)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .toggleStyle(.switch)
            Toggle(isOn: $model.showStepIndicator) {
                Text(ui("Adım göstergesi", "Step indicator"))
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .toggleStyle(.switch)
            .help(ui("Sağ üstte 3 saniye görünür.", "Appears at the top right for 3 seconds."))
            Button {
                model.resetQueuePosition()
            } label: {
                Label(ui("Hızlı Sıra konumunu sıfırla", "Reset Quick Queue position"),
                      systemImage: "arrow.counterclockwise")
                    .frame(maxWidth: .infinity, minHeight: 30)
            }
            .buttonStyle(.bordered)
            .disabled(model.queuePosition == nil)
            .help(ui("Göstergeyi sağ üst köşeye taşı.", "Return the indicator to the top right."))
        }
    }
}

private struct PermissionsView: View {
    @ObservedObject var model: AppModel
    @Environment(\.panoTheme) private var theme
    @Environment(\.panoLanguage) private var ui
    @State private var granted = PasteWatcher.trusted

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label(ui("Erişilebilirlik", "Accessibility"), systemImage: "accessibility")
                .font(.system(size: 16, weight: .semibold))
            Label(granted ? ui("İzin verildi", "Allowed") : ui("İzin verilmedi", "Not allowed"),
                  systemImage: granted ? "checkmark.circle.fill" : "exclamationmark.circle.fill")
                .foregroundColor(granted ? theme.accent : theme.warning)
            Text(ui("Pano, sıralı yapıştırma sırasında ⌘V’yi algılayıp sonraki değeri hazırlamak için bu izni kullanır.",
                    "Pano uses this permission to detect ⌘V and prepare the next value during a sequence."))
            if !granted {
                Text(ui("Gizlilik ve Güvenlik → Erişilebilirlik’te Pano’yu aç. Pano listede yoksa + ile çalışan uygulamayı ekle.",
                        "Enable Pano in Privacy & Security → Accessibility. If missing, use + to add the running app."))
                    .foregroundColor(theme.dim)
                Text(ui("Pano zaten açıksa eski kaydı − ile kaldırıp aşağıdaki kopyayı + ile yeniden ekle.",
                        "If Pano is already enabled, remove the old entry with − and add the copy below with +."))
                    .foregroundColor(theme.dim)
            }
            Text(Bundle.main.bundleURL.path)
                .font(.caption.monospaced())
                .textSelection(.enabled)
            Button {
                // Tam ekran panel, Sistem Ayarları’nın önünde kalmasın.
                model.hide()
                if !PasteWatcher.openAccessibilitySettings() {
                    model.openSettings(.permissions)
                }
            } label: {
                Label(ui("Erişilebilirlik ayarlarını aç", "Open Accessibility Settings"),
                      systemImage: "arrow.up.forward.square")
                    .frame(maxWidth: .infinity, minHeight: 36)
                    .foregroundColor(theme.panel)
                    .background(theme.accent, in: RoundedRectangle(cornerRadius: 9))
            }
            .buttonStyle(.plain)
        }
        .fixedSize(horizontal: false, vertical: true)
        .task {
            while !Task.isCancelled {
                granted = PasteWatcher.trusted
                await AppModel.wait(1)
            }
        }
    }
}

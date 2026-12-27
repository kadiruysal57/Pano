import SwiftUI
import Sparkle
import ServiceManagement

@MainActor
final class Maintenance: ObservableObject {
    static let shared = Maintenance()
    let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0.0.0"
    private var sparkle: SPUStandardUpdaterController?
    private var schedule: Task<Void, Never>?
    @Published var automatic = UserDefaults.standard.object(forKey: "checkGitHub") as? Bool ?? true {
        didSet {
            UserDefaults.standard.set(automatic, forKey: "checkGitHub")
            start()
        }
    }
    @Published private(set) var checking = false
    @Published private(set) var available: String?
    @Published private(set) var checked = false
    @Published private(set) var failed = false
    @Published var removalError: String?

    func start() {
        schedule?.cancel()
        guard automatic else { return }
        schedule = Task {
            while !Task.isCancelled {
                let last = UserDefaults.standard.object(forKey: "lastGitHubCheck") as? Date
                let age = last.map { -$0.timeIntervalSinceNow } ?? 86400
                if age >= 86400 || age < 0 {
                    await check()
                }
                await AppModel.wait(available == nil ? 3600 : 86400)
            }
        }
    }

    func check() async {
        guard !checking else { return }
        checking = true
        failed = false
        defer { checking = false }
        do {
            let url = URL(string: "https://api.github.com/repos/kadiruysal57/Pano/releases/latest")!
            var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 20)
            request.setValue("Pano/\(version)", forHTTPHeaderField: "User-Agent")
            let (data, response) = try await URLSession.shared.data(for: request)
            try Task.checkCancellation()
            guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
            let release = try JSONDecoder().decode(GitHubRelease.self, from: data)
            available = try release.newer(than: version)
            checked = true
            // Yeniden açılışta bekleyen sürümü tekrar doğrula.
            UserDefaults.standard.set(available == nil ? Date() : nil, forKey: "lastGitHubCheck")
        } catch {
            if !Task.isCancelled { failed = true }
        }
    }

    func install(_ model: AppModel) {
        guard available != nil, model.draft == nil else { return }
        model.hide()
        if sparkle == nil {
            sparkle = SPUStandardUpdaterController(startingUpdater: true, updaterDelegate: nil, userDriverDelegate: nil)
        }
        sparkle?.checkForUpdates(nil)
    }

    func uninstall(_ model: AppModel) {
        let app = Bundle.main.bundleURL
        let ui = model.ui
        guard model.draft == nil, Installation.removable(app), sparkle?.updater.sessionInProgress != true,
              Bundle.main.bundleIdentifier == "com.pano.app" else {
            removalError = ui("Taslağını kaydet ve güncellemenin bitmesini bekle.", "Save your draft and wait for the update to finish.")
            return
        }
        let login = SMAppService.mainApp
        let enabled = login.status == .enabled || login.status == .requiresApproval
        do {
            if enabled { try login.unregister() }
            do {
                try FileManager.default.trashItem(at: app, resultingItemURL: nil)
            } catch {
                if enabled { try login.register() }
                throw error
            }
            NSApp.terminate(nil)
        } catch {
            removalError = error.localizedDescription
        }
    }
}

struct MaintenanceView: View {
    @ObservedObject var model: AppModel
    @ObservedObject private var service = Maintenance.shared
    @Environment(\.panoLanguage) private var ui
    @Environment(\.panoTheme) private var theme
    @State private var confirming = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Pano  \(service.version)").font(.headline)
            Toggle(ui("GitHub’da her gün güncelleme ara", "Check GitHub daily for updates"), isOn: $service.automatic)
                .toggleStyle(.switch)
            if service.failed {
                Text(ui("Sürüm doğrulanamadı. Tekrar dene.", "Could not verify the release. Try again."))
                    .foregroundColor(theme.warning)
            } else if let next = service.available {
                Text(ui("Yeni sürüm: \(next)", "New version: \(next)")).foregroundColor(theme.accent)
            } else if service.checked {
                Text(ui("Pano güncel.", "Pano is up to date.")).foregroundColor(theme.dim)
            }
            HStack {
                Button(service.checking ? ui("Denetleniyor…", "Checking…") : ui("Şimdi denetle", "Check now")) {
                    Task { await service.check() }
                }.disabled(service.checking)
                if service.available != nil {
                    Button(ui("Güncelle…", "Update…")) { service.install(model) }
                        .disabled(model.draft != nil || service.checking)
                }
            }
            Divider()
            if model.draft != nil {
                Text(ui("Güncellemeden veya kaldırmadan önce taslağını kaydet.", "Save your draft before updating or uninstalling."))
            } else if !Installation.removable(Bundle.main.bundleURL) {
                Text(ui("Kaldırmak için Uygulamalar klasöründeki Pano’yu aç.", "To uninstall, open Pano from Applications."))
            } else if confirming {
                Text(ui("Pano Çöp Sepeti’ne taşınacak. Kartların ve ayarların korunacak.", "Pano will move to the Trash. Your cards and preferences will be kept."))
                HStack {
                    Button(ui("Vazgeç", "Cancel")) { confirming = false }
                    Button(ui("Çöp Sepeti’ne taşı", "Move to Trash"), role: .destructive) {
                        service.uninstall(model)
                    }
                }
            } else {
                Button(ui("Pano’yu kaldır…", "Uninstall Pano…"), role: .destructive) {
                    service.removalError = nil
                    confirming = true
                }
            }
            if let error = service.removalError { Text(error).foregroundColor(theme.warning) }
        }
        .buttonStyle(.bordered)
        .fixedSize(horizontal: false, vertical: true)
    }
}

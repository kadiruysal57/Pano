import Foundation

extension Interactions {
    static func checkRelease() {
        func release(_ tag: String, preview: Bool = false, complete: Bool = true) -> GitHubRelease {
            let names = complete ? ["Pano-\(tag.dropFirst()).dmg", "appcast.xml"] : ["appcast.xml"]
            return GitHubRelease(tag_name: tag, draft: false, prerelease: preview,
                                 assets: names.map { .init(name: $0) })
        }
        do {
            let latest = release("v1.10.0")
            check(try latest.newer(than: "1.9.9") == "1.10.0", "Sürüm numaraları sayısal karşılaştırılmalı")
            check(try latest.newer(than: "1.10.0") == nil, "Aynı sürüm önerilmemeli")
            check(try latest.newer(than: "2.0.0") == nil, "Eski sürüm önerilmemeli")
        } catch { check(false, "Geçerli sürüm kabul edilmeli") }
        for item in [release("v2.0.0", preview: true), release("v2.0.0", complete: false), release("v2.bad")] {
            do {
                _ = try item.newer(than: "1.0.0")
                check(false, "Eksik veya geçersiz sürüm reddedilmeli")
            } catch {}
        }
        for path in ["/Volumes/Pano/Pano.app", "/Applications/Other.app", "/tmp/build/Pano.app"] {
            check(!Installation.removable(URL(fileURLWithPath: path)), "Güvensiz kaldırma hedefi")
        }
        check(Installation.removable(URL(fileURLWithPath: "/Applications/Pano.app")), "Kurulu Pano kaldırılabilmeli")
    }
}

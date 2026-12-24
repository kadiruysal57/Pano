import Foundation

struct GitHubRelease: Decodable {
    let tag_name: String
    let draft: Bool
    let prerelease: Bool
    let assets: [Asset]
    struct Asset: Decodable { let name: String }

    func newer(than installed: String) throws -> String? {
        guard !draft, !prerelease, tag_name.range(of: #"^v[0-9]+\.[0-9]+\.[0-9]+$"#, options: .regularExpression) != nil
        else { throw URLError(.cannotParseResponse) }
        let version = String(tag_name.dropFirst())
        guard version.compare(installed, options: .numeric) == .orderedDescending else { return nil }
        let names = Set(assets.map(\.name))
        guard names.contains("appcast.xml"), names.contains("Pano-\(version).dmg") else {
            throw URLError(.resourceUnavailable)
        }
        return version
    }
}

enum Installation {
    static func removable(_ url: URL, home: URL = FileManager.default.homeDirectoryForCurrentUser) -> Bool {
        let allowed = [URL(fileURLWithPath: "/Applications"), home.appendingPathComponent("Applications")]
        return allowed.contains {
            let target = $0.appendingPathComponent("Pano.app").standardizedFileURL.path
            return url.standardizedFileURL.path == target && url.resolvingSymlinksInPath().path == target
        }
    }
}

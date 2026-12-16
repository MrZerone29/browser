import Foundation

/// Reads `userscript.txt` files shipped inside the app bundle.
enum BundledUserScripts {
    static func load(from bundle: Bundle = .main) -> [UserScript] {
        let urls = bundle.urls(forResourcesWithExtension: "user.js", subdirectory: "userscripts")
            ?? bundle.urls(forResourcesWithExtension: "txt", subdirectory: "userscripts")
            ?? []
        return urls.compactMap { resource -> UserScript? in
            // Bundle URLs are NSURL on Linux and URL on Apple platforms.
            let url = resource as URL
            guard let data = try? Data(contentsOf: url),
                  let source = String(data: data, encoding: .utf8) else { return nil }
            let name = url.deletingPathExtension().lastPathComponent
            return UserScriptParser.script(named: name, source: source)
        }
    }
}

/// Persists installed userscripts as JSON in Application Support.
final class UserScriptStore {
    private(set) var scripts: [UserScript] = []
    private let fileURL: URL

    init(directory: URL? = nil) {
        let base = directory ?? FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSTemporaryDirectory())
        try? FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        fileURL = base.appendingPathComponent("userscripts.json")
        load()
    }

    func load() {
        guard let data = try? Data(contentsOf: fileURL),
              let decoded = try? JSONDecoder().decode([UserScript].self, from: data) else { return }
        scripts = decoded
    }

    private func persist() {
        guard let data = try? JSONEncoder().encode(scripts) else { return }
        try? data.write(to: fileURL, options: .atomic)
    }

    func add(_ script: UserScript) {
        scripts.append(script)
        persist()
    }

    func update(_ script: UserScript) {
        guard let index = scripts.firstIndex(where: { $0.id == script.id }) else { return }
        scripts[index] = script
        persist()
    }

    func remove(id: UUID) {
        scripts.removeAll { $0.id == id }
        persist()
    }

    func toggle(id: UUID) {
        guard let index = scripts.firstIndex(where: { $0.id == id }) else { return }
        scripts[index].enabled.toggle()
        persist()
    }
}

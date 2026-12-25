// mCONTACTS : ce que Contacts ne garde pas (favoris, récents, notes, listes intelligentes) et les réglages.
import Foundation

enum PresenceMode: String, Codable, CaseIterable { case both, menubar, dock }
enum ThemeMode: String, Codable, CaseIterable { case dark, light, auto }
enum Reminder: String, Codable, CaseIterable { case never, eve, day }
enum CallApp: String, Codable, CaseIterable { case phone, facetimeAudio }
enum WriteApp: String, Codable, CaseIterable { case messages, whatsapp, signal, telegram }
enum MapsApp: String, Codable, CaseIterable { case apple, google }
struct Shortcut: Codable, Equatable { var code: Int; var mods: UInt32; var label: String }

struct Settings: Codable, Equatable {
    var presence = PresenceMode.both, theme = ThemeMode.dark, language = "auto"
    var shortcut: Shortcut? = Shortcut(code: 8, mods: 6144, label: "⌃⌥C")   // ⌃ = 4096, ⌥ = 2048
    var account = "", byFamily = false, country = "33", reminder = Reminder.eve
    var zoom = 1.0, legible = false, textSize = 1.0, animations = true
    var call = CallApp.phone, write = WriteApp.messages, maps = MapsApp.apple, quick = true, confirmCalls = true
    var checkUpdates = true, autoInstall = false
}

struct LocalData: Codable {
    var favorites: [String] = [], recents: [String: Date] = [:], notes: [String: String] = [:], smart: [SmartList] = []
    /// Une fiche recréée par l'annulation d'un nettoyage change d'identifiant : favori, note et passage récent la suivent.
    mutating func rename(_ map: [String: String]) {
        for (old, new) in map where old != new {
            if let i = favorites.firstIndex(of: old) { if favorites.contains(new) { favorites.remove(at: i) } else { favorites[i] = new } }
            if let n = notes.removeValue(forKey: old) { let had = notes[new] ?? ""; notes[new] = had.isEmpty || n.contains(had) ? n : had.contains(n) ? had : had + "\n" + n }
            if let d = recents.removeValue(forKey: old) { recents[new] = max(d, recents[new] ?? d) }
        }
    }
}

enum LocalStore {
    static let isDev = (Bundle.main.bundleIdentifier ?? "dev").hasSuffix("dev")
    static let folder = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent(isDev ? "mCONTACTS DEV" : "mCONTACTS", isDirectory: true)
    private static var file: URL { folder.appendingPathComponent("donnees.json") }
    static func load() -> LocalData {
        guard let d = try? Data(contentsOf: file) else { return LocalData() }
        if let v = try? JSONDecoder().decode(LocalData.self, from: d) { return v }
        // Fichier illisible : mis de côté, jamais écrasé.
        try? FileManager.default.copyItem(at: file, to: folder.appendingPathComponent("donnees illisibles \(Int(Date().timeIntervalSince1970)).json"))
        return LocalData()
    }
    static func save(_ v: LocalData) throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        try JSONEncoder().encode(v).write(to: file, options: .atomic)
    }
    static func settings() -> Settings { UserDefaults.standard.data(forKey: "reglages").flatMap { try? JSONDecoder().decode(Settings.self, from: $0) } ?? Settings() }
    static func save(_ s: Settings) { if let d = try? JSONEncoder().encode(s) { UserDefaults.standard.set(d, forKey: "reglages") } }
}

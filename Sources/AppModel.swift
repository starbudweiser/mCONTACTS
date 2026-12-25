// mCONTACTS : état de l'appli. Les lectures et écritures de fiches se font hors du fil principal.
import AppKit
import Contacts
import ServiceManagement
import SwiftUI
import UserNotifications

enum Nav: Hashable { case all, favorites, recents, birthdays, group(String), smart(String), account(String) }
enum Sheet: Equatable { case edit(Person), smart, settings, clean, newList }
struct Toast: Equatable { var text: String; var ok: Bool; var id = UUID() }
enum CleanPhase: Equatable { case scanning, ready, working(Int, Int), undoing, finished(Int, [String]), undone([String]) }

@MainActor
final class AppModel: ObservableObject {
    static let shared = AppModel()
    var backend: ContactBackend = CNBackend()
    var preview = false                      // captures et essais : rien n'est enregistré, aucune action ne sort de l'appli
    var now: () -> Date = { Date() }

    @Published var settings = LocalStore.settings() { didSet { if settings != oldValue { settingsChanged(oldValue) } } }
    @Published var local = LocalStore.load() { didSet { saveLocal() } }
    @Published var book = Book() { didSet { reindex() } }
    @Published var query = "" { didSet { if query != oldValue { confirming = nil; command = CommandParser.parse(query, in: visible, code: settings.country); if case let .act(_, p, _, _) = command { selected = p.id } else if case let .find(h) = command, let f = h.first { selected = f.id } } } }
    @Published private(set) var command = Command.none
    @Published var nav = Nav.all
    @Published var selected: String?
    @Published var popPerson: String?
    @Published var sheet: Sheet?
    @Published var toast: Toast?
    @Published var pendingDelete: Person?
    @Published var deleteProgress = 1.0
    @Published var access = CNContactStore.authorizationStatus(for: .contacts)
    @Published var confirming: String?       // appel lancé au clavier, à confirmer
    @Published var shownZoom = 1.0
    @Published var recordingShortcut = false
    @Published var focusTick = 0
    @Published var loaded = false
    // nettoyage
    @Published var issues: [Issue] = []
    @Published var chosen: Set<String> = []
    @Published var phase = CleanPhase.scanning
    @Published var canUndoClean = false

    private(set) var visible: [Person] = []
    private var byID: [String: Person] = [:]
    private var toastTask: Task<Void, Never>?, deleteTask: Task<Void, Never>?, reloadTask: Task<Void, Never>?
    private var writing = 0
    private let queue = DispatchQueue(label: "fr.stephan.mcontacts.fiches", qos: .userInitiated)

    // MARK: chargement
    func start() {
        guard hasAccess else { return }
        NotificationCenter.default.addObserver(forName: .CNContactStoreDidChange, object: nil, queue: .main) { _ in
            MainActor.assumeIsolated {
                let m = AppModel.shared
                m.reloadTask?.cancel()
                m.reloadTask = Task { try? await Task.sleep(for: .milliseconds(600)); if !Task.isCancelled { m.reload() } }
            }
        }
        let b = backend
        work({ try b.restoreNotes() }) { r in if case .failure(let e) = r { self.say(e.localizedDescription) } }
        reload()
    }
    var hasAccess: Bool { access == .authorized }
    func askAccess() {
        CNContactStore().requestAccess(for: .contacts) { _, _ in
            Task { @MainActor in self.access = CNContactStore.authorizationStatus(for: .contacts); self.start() }
        }
    }
    func work<T: Sendable>(_ job: @escaping @Sendable () throws -> T, then: @escaping @MainActor (Result<T, Error>) -> Void) {
        writing += 1
        queue.async { let r = Result { try job() }; Task { @MainActor in self.writing -= 1; then(r) } }
    }
    func reload(then: (@MainActor () -> Void)? = nil) {
        let b = backend
        work({ try b.load() }) { r in
            switch r {
            case .success(let v):
                self.book = v; self.loaded = true
                if self.selected == nil || self.person(self.selected) == nil { self.selected = self.listing.first?.id }
                self.scheduleReminders()
            case .failure(let e): self.say(e.localizedDescription)
            }
            then?()
        }
    }
    private func reindex() {
        let hidden = pendingDelete?.id
        visible = book.people.filter { $0.id != hidden }.sorted(by: before)
        byID = Dictionary(visible.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        command = CommandParser.parse(query, in: visible, code: settings.country)
    }
    private func before(_ a: Person, _ b: Person) -> Bool {
        let k = { (p: Person) in self.settings.byFamily && !p.family.isEmpty ? "\(p.family) \(p.given)" : p.name }
        return k(a).localizedStandardCompare(k(b)) == .orderedAscending
    }
    func person(_ id: String?) -> Person? { id.flatMap { byID[$0] } }

    // MARK: listes
    func lists(of p: Person) -> [String] { book.groups.filter { $0.members.contains(p.id) }.map(\.name) }
    func people(in n: Nav) -> [Person] {
        switch n {
        case .all: return visible
        case .favorites: let f = Set(local.favorites); return visible.filter { f.contains($0.id) }
        case .recents: return local.recents.sorted { $0.value > $1.value }.compactMap { byID[$0.key] }.prefix(20).map { $0 }
        case .birthdays: return soon(60)
        case .group(let id): let m = Set(book.groups.first { $0.id == id }?.members ?? []); return visible.filter { m.contains($0.id) }
        case .smart(let id):
            guard let s = local.smart.first(where: { $0.id == id }) else { return [] }
            return matching(s)
        case .account(let id): return visible.filter { $0.accounts.contains(id) }
        }
    }
    func matching(_ s: SmartList) -> [Person] {
        var names: [String: [String]] = [:]
        if s.rules.contains(where: { $0.field == .list }) { for g in book.groups { for m in g.members { names[m, default: []].append(g.name) } } }
        return visible.filter { s.matches($0, note: local.notes[$0.id] ?? "", lists: names[$0.id] ?? []) }
    }
    func soon(_ limit: Int) -> [Person] {
        visible.compactMap { p in p.daysToBirthday(from: now()).map { (p, $0) } }.filter { $0.1 <= limit }.sorted { $0.1 < $1.1 }.map(\.0)
    }
    var listing: [Person] {
        switch command {
        case .none: return people(in: nav)
        case .find(let h): return h
        case .act(_, _, _, let m): return m
        case .askWho: return visible
        case .complete(let p, _, _): return [p]
        case .nobody, .create: return []
        }
    }
    func title(_ n: Nav) -> String {
        switch n {
        case .all: L.t("nav.all"); case .favorites: L.t("nav.fav"); case .recents: L.t("nav.recent"); case .birthdays: L.t("nav.birthdays")
        case .group(let id): book.groups.first { $0.id == id }?.name ?? ""
        case .smart(let id): local.smart.first { $0.id == id }?.name ?? ""
        case .account(let id): book.accounts.first { $0.id == id }?.name ?? ""
        }
    }
    func go(_ n: Nav) { nav = n; query = ""; if let f = people(in: n).first { selected = f.id } }
    func open(_ p: Person, pop: Bool = false) {
        query = ""; selected = p.id
        if pop { popPerson = p.id } else if !people(in: nav).contains(where: { $0.id == p.id }) { nav = .all }
        touch(p)
    }
    func touch(_ p: Person) { local.recents[p.id] = now(); if local.recents.count > 60, let old = local.recents.min(by: { $0.value < $1.value }) { local.recents[old.key] = nil } }
    func when(_ p: Person) -> String {
        guard let n = p.daysToBirthday(from: now()), let d = p.day, let m = p.month else { return "" }
        let f = DateFormatter(); f.locale = Locale(identifier: L.code); f.setLocalizedDateFormatFromTemplate("d MMMM")
        let date = f.string(from: Calendar.current.date(from: DateComponents(year: 2024, month: m, day: d)) ?? Date())
        return "\(date), \(inDays(n))"
    }
    func inDays(_ n: Int) -> String { n == 0 ? L.t("d.today") : n == 1 ? L.t("d.tomorrow") : L.t("d.in", String(n)) }

    // MARK: commandes
    /// Validation au clavier ou par le bouton de la proposition.
    func validate(pop: Bool = false) {
        switch command {
        case .none, .askWho, .nobody: break
        case .find(let h): if let p = h.first(where: { $0.id == selected }) ?? h.first { open(p, pop: pop) }
        case .act(let a, let first, let rest, let all):
            let p = all.first { $0.id == selected } ?? first
            if a != .favorite, Actions.value(a, p) == nil { return }
            if a == .call, settings.confirmCalls, confirming != p.id { confirming = p.id; return }
            confirming = nil
            perform(a, p, text: rest); open(p, pop: pop)
        case .create(let p):
            query = ""
            let b = backend, account = settings.account.isEmpty ? nil : settings.account
            work({ try b.create(p, account: account) }) { r in
                switch r {
                case .success(let id): self.reload { self.selected = id; self.nav = .all; if pop { self.popPerson = id }; self.say(L.t("t.created", p.name), ok: true) }
                case .failure(let e): self.say(e.localizedDescription)
                }
            }
        case .complete(let p, let phone, let email):
            var n = p
            if !phone.isEmpty, !n.phones.contains(where: { Phone.key($0.value, code: settings.country) == Phone.key(phone, code: settings.country) }) { n.phones.append(Val(label: "mobile", value: Phone.pretty(phone))) }
            if !email.isEmpty, !n.emails.contains(where: { fold($0.value) == fold(email) }) { n.emails.append(Val(label: "home", value: email)) }
            query = ""
            if pop { popPerson = p.id }
            store(n, L.t("t.completed", p.name))
        }
    }
    func store(_ p: Person, _ message: String, groups: Set<String>? = nil) {
        let b = backend
        work({ try b.save(p); if let groups { try b.setGroups(p.id, groups) } }) { r in
            self.reload { self.selected = p.id }
            switch r { case .success: self.say(message, ok: true); case .failure(let e): self.say(e.localizedDescription) }
        }
    }
    func perform(_ a: Act, _ p: Person, text: String = "", value: String? = nil) {
        if a == .favorite { if !local.favorites.contains(p.id) { local.favorites.append(p.id) }; say(L.t("t.fav", p.name), ok: true); return }
        guard let v = value ?? Actions.value(a, p) else { say(L.t("u.missing", p.name)); return }
        touch(p)
        if a == .copy { copy(v); return }
        if preview { return }
        guard let url = Actions.url(a, v, text: text, settings) else { say(L.t("t.noApp")); return }
        NSWorkspace.shared.open(url, configuration: NSWorkspace.OpenConfiguration()) { _, e in if e != nil { Task { @MainActor in self.say(L.t("t.noApp")) } } }
    }
    func copy(_ s: String) {
        if !preview { NSPasteboard.general.clearContents(); NSPasteboard.general.setString(s, forType: .string) }
        say(L.t("t.copied", s), ok: true)
    }
    func toggleFavorite(_ p: Person) { if let i = local.favorites.firstIndex(of: p.id) { local.favorites.remove(at: i) } else { local.favorites.append(p.id) } }
    func say(_ s: String, ok: Bool = false) {
        toast = Toast(text: s, ok: ok); toastTask?.cancel()
        toastTask = Task { try? await Task.sleep(for: .seconds(ok ? 2.6 : 6)); if !Task.isCancelled { self.toast = nil } }
    }

    // MARK: glisser-déposer
    var dragged: Person?
    /// Liste affichée dont la fiche peut être retirée : ni une recherche, ni une liste calculée.
    var currentGroup: ContactGroup? { if query.isEmpty, case .group(let id) = nav { return book.groups.first { $0.id == id } }; return nil }
    /// Depuis une liste, la fiche change de liste ; ailleurs, ou avec `keep` (⌥), elle est seulement ajoutée.
    func assign(_ p: Person, to g: ContactGroup, keep: Bool) {
        let from = keep ? nil : currentGroup.flatMap { $0.id != g.id && $0.members.contains(p.id) ? $0 : nil }
        if from == nil, g.members.contains(p.id) { say(L.t("t.already", p.name, g.name)); return }
        let b = backend
        work({ try b.assign(p.id, to: g.id, from: from?.id) }) { r in
            self.reload()
            switch r { case .success: self.say(from.map { L.t("t.moved", p.name, $0.name, g.name) } ?? L.t("t.added", p.name, g.name), ok: true); case .failure(let e): self.say(e.localizedDescription) }
        }
    }
    func takeOut(_ p: Person, of g: ContactGroup) {
        store(p, L.t("t.out", p.name, g.name), groups: Set(book.groups.filter { $0.id != g.id && $0.members.contains(p.id) }.map(\.id)))
    }

    // MARK: suppression différée
    func remove(_ p: Person) {
        flushDelete()
        pendingDelete = p; deleteProgress = 1; reindex(); selected = listing.first?.id; if popPerson == p.id { popPerson = nil }
        deleteTask = Task {
            while deleteProgress > 0 { try? await Task.sleep(for: .milliseconds(50)); if Task.isCancelled { return }; if !hoverDelete { deleteProgress -= 0.01 } }
            flushDelete()
        }
    }
    var hoverDelete = false
    func cancelDelete() { deleteTask?.cancel(); let p = pendingDelete; pendingDelete = nil; hoverDelete = false; reindex(); objectWillChange.send(); nav = .all; selected = p?.id }
    func flushDelete() {
        deleteTask?.cancel(); hoverDelete = false
        guard let p = pendingDelete else { return }
        pendingDelete = nil; book.people.removeAll { $0.id == p.id }
        let b = backend
        work({ try b.delete(p.id) }) { r in
            if case .failure(let e) = r { self.say(e.localizedDescription) } else { self.local.notes[p.id] = nil; self.local.favorites.removeAll { $0 == p.id }; self.local.recents[p.id] = nil }
            self.reload()
        }
    }
    /// Une écriture est en cours ou une suppression attend encore.
    var unfinished: Bool { writing > 0 || pendingDelete != nil }
    /// Avant de quitter : la suppression annoncée est menée à son terme, puis on attend la fin des écritures.
    /// Sans bloquer le fil principal : la lecture des notes par l'app Contacts en a besoin.
    func finish(then: @escaping @MainActor () -> Void) {
        flushDelete()
        queue.async { DispatchQueue.main.async { MainActor.assumeIsolated { if self.unfinished { self.finish(then: then) } else { then() } } } }
    }

    // MARK: nettoyage
    func scan() {
        phase = .scanning
        let b = backend, code = settings.country
        work({ (Cleaner.scan(try b.loadRaw(), code: code), b.canUndoClean) }) { r in
            switch r {
            case .success(let (found, undo)): self.issues = found; self.chosen = Set(found.filter(\.kind.safe).map(\.id)); self.canUndoClean = undo; self.phase = .ready
            case .failure(let e): self.issues = []; self.phase = .finished(0, [e.localizedDescription])
            }
        }
    }
    func openClean() { if pendingDelete != nil { say(L.t("clean.pending")); return }; sheet = .clean; if case .working = phase { return }; if phase == .undoing { return }; scan() }
    func clean() { run(issues.filter { chosen.contains($0.id) }) }
    func merge(_ from: ContactGroup, into: ContactGroup) {
        guard pendingDelete == nil else { say(L.t("clean.pending")); return }
        sheet = .clean; run([Issue(id: "manuel", kind: .groups, title: into.name, detail: "", fix: .mergeGroups(keep: into, drop: [from]))])
    }
    private func run(_ list: [Issue]) {
        guard !list.isEmpty else { return }
        let b = backend, code = settings.country
        phase = .working(0, list.count)
        work({ () -> (CleanResult, [Fix]) in
            let fixes = Cleaner.plan(list, in: try b.loadRaw(), code: code)
            let r = try b.clean(fixes) { n in Task { @MainActor in if case .working = self.phase { self.phase = .working(n, fixes.count) } } }
            return (r, fixes)
        }) { r in
            switch r {
            case .success(let (v, fixes)): self.adopt(fixes); self.canUndoClean = b.canUndoClean; self.phase = .finished(v.done, v.failures)
            case .failure(let e): self.phase = .finished(0, [e.localizedDescription])
            }
            self.nav = .all; self.reload()
        }
    }
    /// Favoris et notes locales d'une fiche fusionnée passent à la fiche gardée, sans effacer l'original (annulation possible).
    private func adopt(_ fixes: [Fix]) {
        for case let .mergePeople(k, d) in fixes {
            if !local.favorites.contains(k.id), d.contains(where: { local.favorites.contains($0.id) }) { local.favorites.append(k.id) }
            for x in d { if let n = local.notes[x.id], !n.isEmpty, !(local.notes[k.id] ?? "").contains(n) { local.notes[k.id] = [local.notes[k.id] ?? "", n].filter { !$0.isEmpty }.joined(separator: "\n") } }
        }
    }
    func undoClean() {
        phase = .undoing
        let b = backend
        work({ try b.undoClean() }) { r in
            switch r { case .success(let v): self.local.rename(v.renamed); self.phase = .undone(v.failures); case .failure(let e): self.phase = .finished(0, [e.localizedDescription]) }
            self.canUndoClean = b.canUndoClean; self.reload()
        }
    }

    // MARK: réglages
    private func saveLocal() { guard !preview else { return }; do { try LocalStore.save(local) } catch { say(error.localizedDescription) } }
    private func settingsChanged(_ old: Settings) {
        if !preview { LocalStore.save(settings) }
        if settings.language != old.language { L.force(settings.language); AppDelegate.shared?.refreshMenu() }
        Fonts.apply(settings.legible)
        if settings.theme != old.theme { applyTheme() }
        if settings.byFamily != old.byFamily { reindex() }
        if settings.presence != old.presence { Presence.shared.apply() }
        if settings.shortcut != old.shortcut { HotKey.register(settings.shortcut) }
        if settings.zoom != old.zoom { AppDelegate.shared?.applyZoom() }
        if settings.reminder != old.reminder || settings.language != old.language { scheduleReminders() }
    }
    func applyTheme() { Socle.apply(settings.theme == .dark ? .dark : settings.theme == .light ? .light : .system) }
    func zoom(_ step: Int) {
        let area = AppDelegate.shared?.window?.screen?.visibleFrame.size ?? NSScreen.main?.visibleFrame.size ?? AppDelegate.base
        settings.zoom = InterfaceZoom.next(from: shownZoom, step: step, in: InterfaceZoom.available(in: area, base: AppDelegate.base))
    }
    var opensAtLogin: Bool { SMAppService.mainApp.status == .enabled }
    func setLogin(_ on: Bool) { do { if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() } } catch { say(error.localizedDescription) }; objectWillChange.send() }
    var animated: Bool { settings.animations && !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion && !preview }

    /// Au plus 60 rappels à venir ; macOS n'en garde que 64.
    func scheduleReminders() {
        guard !preview, !AppDelegate.isQuiet, Bundle.main.bundleURL.pathExtension == "app" else { return }
        let center = UNUserNotificationCenter.current(), mode = settings.reminder
        center.removeAllPendingNotificationRequests()
        guard mode != .never else { return }
        let list = soon(365).prefix(60).map { ($0.id, $0.name, $0.daysToBirthday(from: now()) ?? 0) }
        guard !list.isEmpty else { return }
        center.requestAuthorization(options: [.alert, .sound]) { ok, _ in
            guard ok else { return }
            let cal = Calendar.current, today = cal.startOfDay(for: Date())
            for (id, name, n) in list {
                guard let day = cal.date(byAdding: .day, value: mode == .eve ? n - 1 : n, to: today), let at = cal.date(bySettingHour: 9, minute: 0, second: 0, of: day), at > Date() else { continue }
                let c = UNMutableNotificationContent(); c.title = L.t("rem.title", name); c.body = L.t(mode == .eve ? "rem.eve" : "rem.day"); c.sound = .default
                center.add(UNNotificationRequest(identifier: "anniv-\(id)", content: c, trigger: UNCalendarNotificationTrigger(dateMatching: cal.dateComponents([.year, .month, .day, .hour, .minute], from: at), repeats: false)))
            }
        }
    }
}

enum Actions {
    static func value(_ a: Act, _ p: Person) -> String? {
        switch a {
        case .call, .message: p.phones.first?.value
        case .mail: p.emails.first?.value
        case .facetime, .copy: p.phones.first?.value ?? p.emails.first?.value
        case .map: p.addresses.first?.line
        case .favorite: nil
        }
    }
    static func url(_ a: Act, _ v: String, text: String, _ s: Settings) -> URL? {
        func enc(_ t: String) -> String { t.addingPercentEncoding(withAllowedCharacters: .alphanumerics.union(CharacterSet(charactersIn: "-._~"))) ?? "" }
        let local = Phone.digits(v), intl = Phone.key(v, code: s.country), bare = intl.replacingOccurrences(of: "+", with: "")
        let raw: String
        switch a {
        case .call: raw = s.call == .phone ? "tel:\(local)" : "facetime-audio://\(local)"
        case .facetime: raw = "facetime://" + (v.contains("@") ? enc(v) : local)
        case .message:
            switch s.write {
            case .messages: raw = "sms:\(local)" + (text.isEmpty ? "" : "&body=\(enc(text))")
            case .whatsapp: raw = "whatsapp://send?phone=\(bare)" + (text.isEmpty ? "" : "&text=\(enc(text))")
            case .signal: raw = "sgnl://signal.me/#p/\(intl)"
            case .telegram: raw = "tg://resolve?phone=\(bare)" + (text.isEmpty ? "" : "&text=\(enc(text))")
            }
        case .mail: raw = "mailto:\(enc(v).replacingOccurrences(of: "%40", with: "@"))" + (text.isEmpty ? "" : "?subject=\(enc(text))")
        case .map: raw = s.maps == .apple ? "maps://?daddr=\(enc(v))" : "https://www.google.com/maps/dir/?api=1&destination=\(enc(v))"
        case .copy, .favorite: return nil
        }
        return URL(string: raw)
    }
}

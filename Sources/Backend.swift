// mCONTACTS : accès aux fiches. CNBackend écrit dans Contacts ; DemoBackend garde tout en mémoire (essais et captures).
import AppKit
import Contacts

struct Trouble: LocalizedError { let text: String; init(_ t: String) { text = t }; var errorDescription: String? { text } }
struct CleanResult { var done = 0; var failures: [String] = []; var renamed: [String: String] = [:] }   // renamed : ancien identifiant → nouveau

protocol ContactBackend: AnyObject, Sendable {
    func load() throws -> Book                 // fiches réunies par macOS, pour l'affichage
    func loadRaw() throws -> Book              // une fiche par compte, pour le nettoyage
    func save(_ p: Person) throws
    func create(_ p: Person, account: String?) throws -> String
    func delete(_ id: String) throws
    func setGroups(_ person: String, _ groups: Set<String>) throws
    /// Met la fiche dans la liste `to` ; avec `from`, la retire aussi de cette liste. Tout ou rien.
    func assign(_ person: String, to: String, from: String?) throws
    func createGroup(_ name: String, account: String?) throws
    func clean(_ fixes: [Fix], progress: @escaping @Sendable (Int) -> Void) throws -> CleanResult
    var canUndoClean: Bool { get }
    func undoClean() throws -> CleanResult
    func restoreNotes() throws                 // reprise après une interruption
}

final class CNBackend: ContactBackend, @unchecked Sendable {
    /// Un magasin neuf à chaque accès : un magasin gardé peut rendre un état périmé après une écriture faite par un autre.
    var store: CNContactStore { CNContactStore() }
    static let singles: [String] = [CNContactNamePrefixKey, CNContactGivenNameKey, CNContactMiddleNameKey, CNContactFamilyNameKey, CNContactPreviousFamilyNameKey, CNContactNameSuffixKey, CNContactNicknameKey, CNContactOrganizationNameKey, CNContactDepartmentNameKey, CNContactJobTitleKey, CNContactPhoneticGivenNameKey, CNContactPhoneticMiddleNameKey, CNContactPhoneticFamilyNameKey, CNContactPhoneticOrganizationNameKey]
    static let lists: [String] = [CNContactPhoneNumbersKey, CNContactEmailAddressesKey, CNContactPostalAddressesKey, CNContactUrlAddressesKey, CNContactRelationsKey, CNContactSocialProfilesKey, CNContactInstantMessageAddressesKey, CNContactDatesKey]
    static let light: [CNKeyDescriptor] = ([CNContactIdentifierKey, CNContactTypeKey, CNContactGivenNameKey, CNContactFamilyNameKey, CNContactNicknameKey, CNContactOrganizationNameKey, CNContactJobTitleKey, CNContactPhoneNumbersKey, CNContactEmailAddressesKey, CNContactPostalAddressesKey, CNContactRelationsKey, CNContactBirthdayKey, CNContactThumbnailImageDataKey] as [CNKeyDescriptor])
    static let full: [CNKeyDescriptor] = (singles + lists + [CNContactIdentifierKey, CNContactTypeKey, CNContactBirthdayKey, CNContactNonGregorianBirthdayKey, CNContactImageDataKey, CNContactThumbnailImageDataKey, CNContactImageDataAvailableKey]) as [CNKeyDescriptor] + [CNContactVCardSerialization.descriptorForRequiredKeys()]

    // MARK: lecture
    static func person(_ c: CNContact) -> Person {
        var p = Person(id: c.identifier)
        p.given = c.givenName; p.family = c.familyName; p.nickname = c.nickname; p.org = c.organizationName; p.job = c.jobTitle
        p.phones = c.phoneNumbers.map { Val(id: $0.identifier, label: $0.label ?? "", value: $0.value.stringValue) }
        p.emails = c.emailAddresses.map { Val(id: $0.identifier, label: $0.label ?? "", value: $0.value as String) }
        p.addresses = c.postalAddresses.map { Addr(id: $0.identifier, label: $0.label ?? "", street: $0.value.street, zip: $0.value.postalCode, city: $0.value.city, country: $0.value.country) }
        p.relations = c.contactRelations.map { Val(id: $0.identifier, label: $0.label ?? "", value: $0.value.name) }
        p.day = c.birthday?.day; p.month = c.birthday?.month
        if let y = c.birthday?.year, y > 1605 { p.year = y }
        p.thumb = c.thumbnailImageData
        return p
    }
    private func fetch(_ predicate: NSPredicate?, unified: Bool, keys: [CNKeyDescriptor]) throws -> [CNContact] {
        let r = CNContactFetchRequest(keysToFetch: keys); r.predicate = predicate; r.unifyResults = unified
        var out: [CNContact] = []
        try store.enumerateContacts(with: r) { c, _ in out.append(c) }
        return out
    }
    static func accountName(_ c: CNContainer) -> String {
        if !c.name.isEmpty, c.name != "Card" { return c.name }
        switch c.type { case .cardDAV: return "iCloud"; case .exchange: return "Exchange"; default: return L.t("account.local") }
    }
    private func read(unified: Bool) throws -> Book {
        var b = Book(), at: [String: Int] = [:]
        for c in try store.containers(matching: nil) {
            b.accounts.append(Account(id: c.identifier, name: Self.accountName(c)))
            for x in try fetch(CNContact.predicateForContactsInContainer(withIdentifier: c.identifier), unified: unified, keys: Self.light) {
                if let i = at[x.identifier] { b.people[i].accounts.append(c.identifier) } else { at[x.identifier] = b.people.count; var p = Self.person(x); p.accounts = [c.identifier]; b.people.append(p) }
            }
            for g in try store.groups(matching: CNGroup.predicateForGroupsInContainer(withIdentifier: c.identifier)) {
                let m = try fetch(CNContact.predicateForContactsInGroup(withIdentifier: g.identifier), unified: unified, keys: [CNContactIdentifierKey as CNKeyDescriptor])
                b.groups.append(ContactGroup(id: g.identifier, name: g.name, account: c.identifier, members: m.map(\.identifier)))
            }
        }
        // Deux comptes du même nom : on les numérote pour les distinguer.
        for (name, same) in Dictionary(grouping: b.accounts.indices, by: { b.accounts[$0].name }) where same.count > 1 { for (n, i) in same.enumerated() { b.accounts[i].name = "\(name) \(n + 1)" } }
        return b
    }
    func load() throws -> Book { try read(unified: true) }
    func loadRaw() throws -> Book { try read(unified: false) }

    // MARK: écriture
    /// Reporte seulement ce qui a changé ; les autres champs de la fiche ne sont pas touchés.
    static func write(_ p: Person, to c: CNMutableContact) {
        let old = person(c)
        if p.given != old.given { c.givenName = p.given }; if p.family != old.family { c.familyName = p.family }
        if p.nickname != old.nickname { c.nickname = p.nickname }; if p.org != old.org { c.organizationName = p.org }; if p.job != old.job { c.jobTitle = p.job }
        if p.phones != old.phones {
            let had = Dictionary(c.phoneNumbers.map { ($0.identifier, $0) }, uniquingKeysWith: { a, _ in a })
            c.phoneNumbers = p.phones.map { v in let n = CNPhoneNumber(stringValue: v.value); return had[v.id]?.settingValue(n) ?? CNLabeledValue(label: cnLabel(v.label), value: n) }
        }
        if p.emails != old.emails {
            let had = Dictionary(c.emailAddresses.map { ($0.identifier, $0) }, uniquingKeysWith: { a, _ in a })
            c.emailAddresses = p.emails.map { v in had[v.id]?.settingValue(v.value as NSString) ?? CNLabeledValue(label: cnLabel(v.label), value: v.value as NSString) }
        }
        if p.addresses != old.addresses {
            let had = Dictionary(c.postalAddresses.map { ($0.identifier, $0) }, uniquingKeysWith: { a, _ in a })
            c.postalAddresses = p.addresses.map { a in
                let m = (had[a.id]?.value.mutableCopy() as? CNMutablePostalAddress) ?? CNMutablePostalAddress()
                m.street = a.street; m.postalCode = a.zip; m.city = a.city; m.country = a.country
                return had[a.id]?.settingValue(m) ?? CNLabeledValue(label: cnLabel(a.label), value: m)
            }
        }
        if p.relations != old.relations {
            let had = Dictionary(c.contactRelations.map { ($0.identifier, $0) }, uniquingKeysWith: { a, _ in a })
            c.contactRelations = p.relations.map { v in let r = CNContactRelation(name: v.value); return had[v.id]?.settingValue(r) ?? CNLabeledValue(label: cnLabel(v.label), value: r) }
        }
        if (p.day, p.month, p.year) != (old.day, old.month, old.year) {
            if let d = p.day, let m = p.month { var b = DateComponents(); b.calendar = Calendar(identifier: .gregorian); b.day = d; b.month = m; b.year = p.year; c.birthday = b } else { c.birthday = nil }
        }
    }
    static func cnLabel(_ s: String) -> String? {
        switch s { case "": nil; case "mobile": CNLabelPhoneNumberMobile; case "home": CNLabelHome; case "work": CNLabelWork; default: s }
    }
    private func mutable(_ id: String, _ keys: [CNKeyDescriptor]) throws -> CNMutableContact {
        guard let c = try store.unifiedContact(withIdentifier: id, keysToFetch: keys).mutableCopy() as? CNMutableContact else { throw Trouble(L.t("err.gone")) }
        return c
    }
    private func raw(_ ids: [String]) throws -> [String: CNContact] {
        Dictionary(try fetch(CNContact.predicateForContacts(withIdentifiers: ids), unified: false, keys: Self.full).filter { ids.contains($0.identifier) }.map { ($0.identifier, $0) }, uniquingKeysWith: { a, _ in a })
    }
    private func run(_ work: (CNSaveRequest) throws -> Void) throws { let r = CNSaveRequest(); try work(r); try store.execute(r) }

    // MARK: fiches qui portent une note
    /// macOS refuse (erreur 134092) toute modification d'une fiche annotée par une appli sans droit d'Apple sur les notes.
    /// La note est alors mise de côté sur le disque par l'app Contacts, la fiche modifiée, puis la note remise et relue.
    private var journal: URL { LocalStore.folder.appendingPathComponent("notes-en-cours.json") }
    static func locked(_ e: Error) -> Bool {
        let n = e as NSError
        return n.domain == NSCocoaErrorDomain && n.code == 134092 || (n.userInfo[NSUnderlyingErrorKey] as? Error).map(locked) ?? false
    }
    private func run(touching ids: [String], _ work: (CNSaveRequest) throws -> Void) throws {
        do { try run(work); return } catch { if !Self.locked(error) { throw error } }
        try restoreNotes()                                        // une reprise en attente passe d'abord
        let notes: [String: String]
        do { notes = try Notes.read(ids).filter { !$0.value.isEmpty } } catch { throw Trouble(L.t("err.noteLock")) }
        guard !notes.isEmpty else { throw Trouble(L.t("err.noteLock")) }
        try FileManager.default.createDirectory(at: LocalStore.folder, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        try JSONEncoder().encode(notes).write(to: journal, options: .atomic)
        var failure: Error?
        do {
            for id in notes.keys { try Notes.write("", to: id) }
            for attempt in 1...12 {                               // le carnet met un instant à voir la note partie
                do { let r = CNSaveRequest(); try work(r); try CNContactStore().execute(r); failure = nil; break }
                catch { failure = error; if !Self.locked(error) || attempt == 12 { break }; Thread.sleep(forTimeInterval: 0.25) }
            }
        } catch { failure = error }
        try restoreNotes()
        if let failure { throw failure }
    }
    /// Remet les notes mises de côté. Le fichier n'est retiré qu'une fois chaque note relue.
    func restoreNotes() throws {
        guard let d = try? Data(contentsOf: journal) else { return }
        let notes = try JSONDecoder().decode([String: String].self, from: d)
        let now = try Notes.read(Array(notes.keys))
        for (id, text) in notes where now[id] != text {
            // Une note écrite entre-temps n'est pas écrasée : les deux sont gardées.
            let new = now[id] ?? "", full = new.isEmpty || new.contains(text) ? (new.isEmpty ? text : new) : text + "\n\n" + new
            if full != new { try Notes.write(full, to: id); guard try Notes.read([id])[id] == full else { throw Trouble(L.t("err.notes")) } }
        }
        try FileManager.default.removeItem(at: journal)
    }
    /// Identifiants des fiches de chaque compte réunies dans la fiche affichée.
    private func parts(_ id: String) throws -> [CNContact] {
        let shown = try store.unifiedContact(withIdentifier: id, keysToFetch: [CNContactIdentifierKey as CNKeyDescriptor])
        return try fetch(nil, unified: false, keys: [CNContactIdentifierKey as CNKeyDescriptor]).filter { $0.identifier == id || shown.isUnifiedWithContact(withIdentifier: $0.identifier) }
    }

    func save(_ p: Person) throws { let c = try mutable(p.id, Self.light); Self.write(p, to: c); try run(touching: try parts(p.id).map(\.identifier)) { $0.update(c) } }
    func create(_ p: Person, account: String?) throws -> String {
        let c = CNMutableContact(); Self.write(p, to: c)
        if p.fullName.isEmpty, !p.org.isEmpty { c.contactType = .organization }
        try run { $0.add(c, toContainerWithIdentifier: account) }
        return c.identifier
    }
    func delete(_ id: String) throws {
        // Une fiche affichée peut réunir plusieurs comptes : on supprime chacune de ses fiches.
        let all = try parts(id)
        try run { r in for c in all { r.delete(c.mutableCopy() as! CNMutableContact) } }
    }
    private func group(_ id: String) throws -> CNGroup {
        guard let g = try store.groups(matching: CNGroup.predicateForGroups(withIdentifiers: [id])).first else { throw Trouble(L.t("err.goneGroup")) }
        return g
    }
    func setGroups(_ person: String, _ groups: Set<String>) throws {
        let parts = try parts(person)
        let book = try loadRaw()
        var missing: [String] = []
        try run(touching: parts.map(\.identifier)) { r in
            missing = []
            for g in book.groups {
                let mine = parts.filter { g.members.contains($0.identifier) }, wanted = groups.contains(g.id)
                if !wanted { for c in mine { r.removeMember(c, from: try group(g.id)) } }
                else if mine.isEmpty {
                    guard let c = parts.first(where: { x in book.people.contains { $0.id == x.identifier && $0.accounts.contains(g.account) } }) else { missing.append(g.name); continue }
                    r.addMember(c, to: try group(g.id))
                }
            }
        }
        if !missing.isEmpty { throw Trouble(L.t("err.otherAccount", missing.joined(separator: ", "))) }
    }
    func assign(_ person: String, to: String, from: String?) throws {
        let parts = try parts(person), book = try loadRaw()
        guard let g = book.groups.first(where: { $0.id == to }) else { throw Trouble(L.t("err.goneGroup")) }
        let there = parts.contains { g.members.contains($0.identifier) }
        // Contrôle avant toute écriture : sans fiche dans le compte d'arrivée, rien n'est retiré de la liste de départ.
        guard let c = parts.first(where: { x in book.people.contains { $0.id == x.identifier && $0.accounts.contains(g.account) } }) else { throw Trouble(L.t("err.otherAccount", g.name)) }
        let leaving = from == to ? [] : book.groups.first { $0.id == from }.map { f in parts.filter { f.members.contains($0.identifier) } } ?? []
        if there && leaving.isEmpty { return }
        try run(touching: parts.map(\.identifier)) { r in
            if !there { r.addMember(c, to: try group(to)) }
            if let from { for x in leaving { r.removeMember(x, from: try group(from)) } }
        }
        guard try !(members(to) ?? []).isDisjoint(with: parts.map(\.identifier)) else { throw Trouble(L.t("err.assign", g.name)) }
    }
    func createGroup(_ name: String, account: String?) throws { let g = CNMutableGroup(); g.name = name; try run { $0.add(g, toContainerWithIdentifier: account) } }

    // MARK: fusion de fiches
    /// Ajoute à `k` tout ce que `d` a de plus. Rien de `k` n'est remplacé.
    static func absorb(_ d: CNContact, into k: CNMutableContact, code: String = "33") {
        for key in singles where (k.value(forKey: key) as? String ?? "").isEmpty { if let v = d.value(forKey: key) as? String, !v.isEmpty { k.setValue(v, forKey: key) } }
        if k.birthday == nil { k.birthday = d.birthday }
        if k.nonGregorianBirthday == nil { k.nonGregorianBirthday = d.nonGregorianBirthday }
        if k.imageData == nil { k.imageData = d.imageData }
        k.phoneNumbers = merged(k.phoneNumbers, d.phoneNumbers) { Phone.key($0.stringValue, code: code) }
        k.emailAddresses = merged(k.emailAddresses, d.emailAddresses) { fold($0 as String) }
        k.postalAddresses = merged(k.postalAddresses, d.postalAddresses) { fold(squeeze([$0.street, $0.postalCode, $0.city, $0.state, $0.country].joined(separator: " "))) }
        k.urlAddresses = merged(k.urlAddresses, d.urlAddresses) { fold($0 as String) }
        k.contactRelations = merged(k.contactRelations, d.contactRelations) { fold($0.name) }
        k.socialProfiles = merged(k.socialProfiles, d.socialProfiles) { fold($0.service + $0.username + $0.urlString) }
        k.instantMessageAddresses = merged(k.instantMessageAddresses, d.instantMessageAddresses) { fold($0.service + $0.username) }
        k.dates = merged(k.dates, d.dates) { "\($0.day)/\($0.month)/\($0.year)" }
    }
    private static func merged<T>(_ a: [CNLabeledValue<T>], _ b: [CNLabeledValue<T>], _ key: (T) -> String) -> [CNLabeledValue<T>] {
        var seen = Set(a.map { key($0.value) })
        return a + b.filter { seen.insert(key($0.value)).inserted }.map { CNLabeledValue(label: $0.label, value: $0.value) }
    }
    static func copyAll(_ s: CNContact, to t: CNMutableContact) {
        t.contactType = s.contactType
        for key in singles { t.setValue(s.value(forKey: key) as? String ?? "", forKey: key) }
        t.phoneNumbers = s.phoneNumbers; t.emailAddresses = s.emailAddresses; t.postalAddresses = s.postalAddresses; t.urlAddresses = s.urlAddresses
        t.contactRelations = s.contactRelations; t.socialProfiles = s.socialProfiles; t.instantMessageAddresses = s.instantMessageAddresses; t.dates = s.dates
        t.birthday = s.birthday; t.nonGregorianBirthday = s.nonGregorianBirthday; t.imageData = s.imageData
    }

    // MARK: nettoyage
    struct Snapshot: Codable { var date = Date(); var book: Book; var touched: [String] = []; var touchedGroups: [String] = []; var created: [String] = []; var notes: [String: String] = [:]; var renamed: [String: String]? = nil; var undone = false }
    private var backups: URL { LocalStore.folder.appendingPathComponent("Sauvegardes", isDirectory: true) }
    private var last: URL? { (try? FileManager.default.contentsOfDirectory(at: backups, includingPropertiesForKeys: nil))?.filter { FileManager.default.fileExists(atPath: $0.appendingPathComponent("etat.json").path) }.max { $0.lastPathComponent < $1.lastPathComponent } }
    private func snapshot(_ dir: URL) -> Snapshot? { (try? Data(contentsOf: dir.appendingPathComponent("etat.json"))).flatMap { try? JSONDecoder().decode(Snapshot.self, from: $0) } }
    private func keep(_ s: Snapshot, _ dir: URL) throws { try JSONEncoder().encode(s).write(to: dir.appendingPathComponent("etat.json"), options: .atomic) }
    var canUndoClean: Bool { last.flatMap(snapshot).map { !$0.undone && !($0.touched.isEmpty && $0.touchedGroups.isEmpty && $0.created.isEmpty) } ?? false }

    /// Sauvegarde complète, relue avant de continuer : sans elle, aucune écriture.
    private func backup() throws -> (URL, Snapshot) {
        let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "yyyy-MM-dd HH.mm.ss"
        let dir = backups.appendingPathComponent(f.string(from: Date()), isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        let all = try fetch(nil, unified: false, keys: Self.full)
        let archive = dir.appendingPathComponent("fiches.archive")
        try NSKeyedArchiver.archivedData(withRootObject: all, requiringSecureCoding: true).write(to: archive, options: .atomic)
        try CNContactVCardSerialization.data(with: all).write(to: dir.appendingPathComponent("fiches.vcf"), options: .atomic)
        guard try contacts(archive).count == all.count else { throw Trouble(L.t("err.backup")) }
        var book = try loadRaw(); for i in book.people.indices { book.people[i].thumb = nil }
        let s = Snapshot(book: book); try keep(s, dir)
        return (dir, s)
    }
    private func contacts(_ url: URL) throws -> [CNContact] { try NSKeyedUnarchiver.unarchivedObject(ofClasses: [NSArray.self, CNContact.self], from: Data(contentsOf: url)) as? [CNContact] ?? [] }

    func clean(_ fixes: [Fix], progress: @escaping @Sendable (Int) -> Void) throws -> CleanResult {
        var (dir, snap) = try backup(), result = CleanResult()
        for (n, fix) in fixes.enumerated() {
            do { try apply(fix, &snap, dir); result.done += 1 } catch { result.failures.append("\(Self.title(fix)) : \(error.localizedDescription)") }
            progress(n + 1)
        }
        return result
    }
    static func title(_ f: Fix) -> String { switch f { case .tidy(let p), .deletePerson(let p), .mergePeople(let p, _): p.name; case .mergeGroups(let g, _), .deleteGroup(let g): g.name } }

    private func apply(_ fix: Fix, _ s: inout Snapshot, _ dir: URL) throws {
        // L'état est noté avant chaque écriture : l'annulation reste possible même après une interruption.
        switch fix {
        case .tidy(let p):
            guard let c = try raw([p.id])[p.id]?.mutableCopy() as? CNMutableContact else { throw Trouble(L.t("err.gone")) }
            s.touched.append(p.id); try keep(s, dir)
            Self.write(p, to: c); try run(touching: [p.id]) { $0.update(c) }
        case .deletePerson(let p):
            // Les notes d'Apple ne sont lisibles que par l'app Contacts : une fiche « vide » peut en porter une.
            guard try Notes.read([p.id])[p.id] == "" else { throw Trouble(L.t("err.hasNote")) }
            guard let c = try raw([p.id])[p.id], Self.nothingElse(c) else { throw Trouble(L.t("err.hasNote")) }
            s.touched.append(p.id); try keep(s, dir)
            try run { $0.delete(c.mutableCopy() as! CNMutableContact) }
        case .deleteGroup(let g):
            guard try fetch(CNContact.predicateForContactsInGroup(withIdentifier: g.id), unified: false, keys: [CNContactIdentifierKey as CNKeyDescriptor]).isEmpty else { throw Trouble(L.t("err.notEmpty")) }
            try noSubgroups([g])
            s.touchedGroups.append(g.id); try keep(s, dir)
            let m = try group(g.id).mutableCopy() as! CNMutableGroup
            try run { $0.delete(m) }
        case .mergePeople(let k, let d):
            let ids = [k.id] + d.map(\.id), found = try raw(ids)
            guard let keep = found[k.id]?.mutableCopy() as? CNMutableContact, d.allSatisfy({ found[$0.id] != nil }) else { throw Trouble(L.t("err.gone")) }
            let notes = try Notes.read(ids)
            var texts: [String] = []
            for id in ids { if let n = notes[id], !n.isEmpty, !texts.contains(n) { texts.append(n) } }
            for id in ids { s.notes[id] = s.notes[id] ?? notes[id] }
            s.touched += ids; s.touchedGroups += s.book.groups.filter { !Set($0.members).isDisjoint(with: ids) }.map(\.id); try self.keep(s, dir)
            for x in d { Self.absorb(found[x.id]!, into: keep) }
            let book = try loadRaw()
            try run(touching: [k.id]) { r in
                r.update(keep)
                for g in book.groups where !g.members.contains(k.id) && d.contains(where: { g.members.contains($0.id) }) { r.addMember(keep, to: try group(g.id)) }
            }
            // La note réunie est écrite et relue avant toute suppression.
            let note = texts.joined(separator: "\n\n")
            if note != (notes[k.id] ?? "") { try Notes.write(note, to: k.id); guard try Notes.read([k.id])[k.id] == note else { throw Trouble(L.t("err.notes")) } }
            try run { r in for x in d { r.delete(found[x.id]!.mutableCopy() as! CNMutableContact) } }
        case .mergeGroups(let k, let d):
            try noSubgroups(d)
            let book = try loadRaw()
            guard let now = book.groups.first(where: { $0.id == k.id }) else { throw Trouble(L.t("err.goneGroup")) }
            let target = try group(k.id), others = book.groups.filter { g in d.contains { $0.id == g.id } }
            s.touchedGroups += [k.id] + d.map(\.id); try self.keep(s, dir)
            var have = Set(now.members)
            let local = book.people.filter { $0.accounts.contains(k.account) }
            for id in others.flatMap(\.members) where !have.contains(id) {
                guard let p = book.people.first(where: { $0.id == id }) else { continue }
                if p.accounts.contains(k.account) {
                    guard let c = try raw([id])[id] else { continue }
                    try run(touching: [id]) { $0.addMember(c, to: target) }; have.insert(id)
                } else if let twin = local.first(where: { fold($0.name) == fold(p.name) && Cleaner.related($0, p, "33") }) {
                    // Déjà présente dans le compte d'arrivée : pas de copie.
                    if have.insert(twin.id).inserted, let c = try raw([twin.id])[twin.id] { try run(touching: [twin.id]) { $0.addMember(c, to: target) } }
                } else if let c = try raw([id])[id] {
                    let copy = CNMutableContact(); Self.copyAll(c, to: copy)
                    s.created.append(copy.identifier); try self.keep(s, dir)
                    try run { $0.add(copy, toContainerWithIdentifier: k.account); $0.addMember(copy, to: target) }
                    have.insert(id)
                }
            }
            // Contrôle avant de supprimer les groupes devenus inutiles.
            let after = Set(try fetch(CNContact.predicateForContactsInGroup(withIdentifier: k.id), unified: false, keys: [CNContactIdentifierKey as CNKeyDescriptor]).map(\.identifier))
            let needed = Set(now.members + others.filter { $0.account == k.account }.flatMap(\.members)).intersection(book.people.map(\.id))
            guard needed.isSubset(of: after) else { throw Trouble(L.t("err.check")) }
            try run(touching: Array(Set(others.flatMap(\.members)))) { r in for g in d { r.delete(try group(g.id).mutableCopy() as! CNMutableGroup) } }
        }
    }
    /// Membres d'un groupe, ou nil s'il n'existe plus.
    private func members(_ id: String) throws -> Set<String>? {
        guard try !store.groups(matching: CNGroup.predicateForGroups(withIdentifiers: [id])).isEmpty else { return nil }
        return Set(try fetch(CNContact.predicateForContactsInGroup(withIdentifier: id), unified: false, keys: [CNContactIdentifierKey as CNKeyDescriptor]).map(\.identifier))
    }
    static func nothingElse(_ c: CNContact) -> Bool {
        singles.allSatisfy { (c.value(forKey: $0) as? String ?? "").isEmpty } && c.phoneNumbers.isEmpty && c.emailAddresses.isEmpty && c.postalAddresses.isEmpty && c.urlAddresses.isEmpty && c.contactRelations.isEmpty && c.socialProfiles.isEmpty && c.instantMessageAddresses.isEmpty && c.dates.isEmpty && c.birthday == nil && c.nonGregorianBirthday == nil && c.imageData == nil
    }
    private func noSubgroups(_ g: [ContactGroup]) throws {
        for x in g where !(try store.groups(matching: CNGroup.predicateForSubgroupsInGroup(withIdentifier: x.id)).isEmpty) { throw Trouble(L.t("err.subgroups")) }
    }

    func undoClean() throws -> CleanResult {
        guard let dir = last, var s = snapshot(dir), !s.undone else { throw Trouble(L.t("err.noUndo")) }
        let saved = Dictionary(try contacts(dir.appendingPathComponent("fiches.archive")).map { ($0.identifier, $0) }, uniquingKeysWith: { a, _ in a })
        var result = CleanResult(), renamed = s.renamed ?? [:]          // une annulation partielle peut être relancée
        let account = Dictionary(s.book.people.map { ($0.id, $0.accounts.first ?? "") }, uniquingKeysWith: { a, _ in a })
        for id in Array(Set(s.touched)) {
            guard let old = saved[id] else { continue }
            do {
                let here = renamed[id] ?? id
                if let c = try raw([here])[here]?.mutableCopy() as? CNMutableContact { Self.copyAll(old, to: c); try run(touching: [here]) { $0.update(c) }; renamed[id] = here }
                else { let c = CNMutableContact(); Self.copyAll(old, to: c); try run { $0.add(c, toContainerWithIdentifier: account[id]) }; renamed[id] = c.identifier }
                s.renamed = renamed; try keep(s, dir)
                if let n = s.notes[id], let new = renamed[id], try Notes.read([new])[new] != n { try Notes.write(n, to: new) }
                result.done += 1
            } catch { result.failures.append("\(CNContactFormatter.string(from: old, style: .fullName) ?? "?") : \(error.localizedDescription)") }
        }
        for g in s.book.groups where Set(s.touchedGroups).contains(g.id) {
            do {
                let wanted = Set(g.members.map { renamed[$0] ?? $0 })
                // Le résultat est relu : un groupe n'est annoncé rendu que s'il a exactement ses membres d'avant.
                var exact = false
                for _ in 1...4 where !exact {
                    let here = renamed[g.id] ?? g.id, present = try members(here), found = try raw(Array(wanted.union(present ?? [])))
                    var made: CNMutableGroup?
                    try run(touching: Array(found.keys)) { r in
                        let target: CNGroup
                        if present != nil { target = try group(here) } else { let n = CNMutableGroup(); n.name = g.name; r.add(n, toContainerWithIdentifier: g.account); target = n; made = n }
                        for id in wanted.subtracting(present ?? []) { if let c = found[id] { r.addMember(c, to: target) } }
                        for id in (present ?? []).subtracting(wanted) { if let c = found[id] { r.removeMember(c, from: target) } }
                    }
                    if let made { renamed[g.id] = made.identifier; s.renamed = renamed; try keep(s, dir) }
                    exact = try members(renamed[g.id] ?? g.id) == wanted.intersection(found.keys)
                    if !exact { Thread.sleep(forTimeInterval: 0.3) }
                }
                guard exact else { throw Trouble(L.t("err.check")) }
                result.done += 1
            } catch { result.failures.append("\(g.name) : \(error.localizedDescription)") }
        }
        for id in s.created { if let c = try? raw([id])[id] { do { try run { $0.delete(c.mutableCopy() as! CNMutableContact) } } catch { result.failures.append(error.localizedDescription) } } }
        s.undone = result.failures.isEmpty; try keep(s, dir)
        result.renamed = renamed.filter { $0.key != $0.value }
        return result
    }
}

/// Notes des fiches. Le framework les refuse aux applis tierces ; l'app Contacts, elle, les donne avec l'accord de l'utilisateur.
enum Notes {
    private static func script(_ source: String) throws -> NSAppleEventDescriptor {
        var error: NSDictionary?
        let run = { NSAppleScript(source: source)?.executeAndReturnError(&error) }
        let out = Thread.isMainThread ? run() : DispatchQueue.main.sync(execute: run)
        guard error == nil, let out else { throw Trouble(L.t("err.notes")) }
        return out
    }
    private static func quoted(_ s: String) -> String { "\"" + s.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"") + "\"" }
    static func read(_ ids: [String]) throws -> [String: String] {
        var out: [String: String] = [:]
        guard !ids.isEmpty else { return out }
        let list = ids.map(quoted).joined(separator: ", ")
        let d = try script("tell application id \"com.apple.AddressBook\"\nset r to {}\nrepeat with i in {\(list)}\nset n to note of person id (contents of i)\nif n is missing value then set n to \"\"\nset end of r to n\nend repeat\nreturn r\nend tell")
        guard d.numberOfItems == ids.count else { throw Trouble(L.t("err.notes")) }
        for (n, id) in ids.enumerated() { guard let s = d.atIndex(n + 1)?.stringValue else { throw Trouble(L.t("err.notes")) }; out[id] = s }
        return out
    }
    static func write(_ text: String, to id: String) throws { _ = try script("tell application id \"com.apple.AddressBook\"\nset note of person id \(quoted(id)) to \(text.isEmpty ? "missing value" : quoted(text))\nsave\nend tell") }
}

final class DemoBackend: ContactBackend, @unchecked Sendable {
    func restoreNotes() {}
    var book: Book; private var before: Book?
    init(_ b: Book) { book = b }
    func load() -> Book { book }
    func loadRaw() -> Book { book }
    private func at(_ id: String) throws -> Int { guard let i = book.people.firstIndex(where: { $0.id == id }) else { throw Trouble(L.t("err.gone")) }; return i }
    func save(_ p: Person) throws { book.people[try at(p.id)] = p }
    func create(_ p: Person, account: String?) -> String { var n = p; n.accounts = [account ?? book.accounts[0].id]; book.people.append(n); return n.id }
    func delete(_ id: String) throws { book.people.remove(at: try at(id)); for i in book.groups.indices { book.groups[i].members.removeAll { $0 == id } } }
    func setGroups(_ person: String, _ groups: Set<String>) { for i in book.groups.indices { book.groups[i].members.removeAll { $0 == person }; if groups.contains(book.groups[i].id) { book.groups[i].members.append(person) } } }
    func assign(_ person: String, to: String, from: String?) throws {
        guard let i = book.groups.firstIndex(where: { $0.id == to }) else { throw Trouble(L.t("err.goneGroup")) }
        guard book.people[try at(person)].accounts.contains(book.groups[i].account) else { throw Trouble(L.t("err.otherAccount", book.groups[i].name)) }
        if !book.groups[i].members.contains(person) { book.groups[i].members.append(person) }
        if let from, from != to, let j = book.groups.firstIndex(where: { $0.id == from }) { book.groups[j].members.removeAll { $0 == person } }
    }
    func createGroup(_ name: String, account: String?) { book.groups.append(ContactGroup(id: UUID().uuidString, name: name, account: account ?? book.accounts[0].id, members: [])) }
    var canUndoClean: Bool { before != nil }
    func undoClean() throws -> CleanResult { guard let b = before else { throw Trouble(L.t("err.noUndo")) }; book = b; before = nil; return CleanResult(done: 1) }
    func clean(_ fixes: [Fix], progress: @escaping @Sendable (Int) -> Void) throws -> CleanResult {
        before = book; var r = CleanResult()
        for (n, f) in fixes.enumerated() {
            do {
                switch f {
                case .tidy(let p): try save(p)
                case .deletePerson(let p): try delete(p.id)
                case .deleteGroup(let g): book.groups.removeAll { $0.id == g.id }
                case .mergePeople(let k, let d):
                    let i = try at(k.id), others = try d.map { book.people[try at($0.id)] }
                    book.people[i] = Cleaner.union(book.people[i], others)
                    for j in book.groups.indices where !book.groups[j].members.contains(k.id) && d.contains(where: { book.groups[j].members.contains($0.id) }) { book.groups[j].members.append(k.id) }
                    for x in d { try delete(x.id) }
                case .mergeGroups(let k, let d):
                    guard let i = book.groups.firstIndex(where: { $0.id == k.id }) else { throw Trouble(L.t("err.goneGroup")) }
                    for g in book.groups where d.contains(where: { $0.id == g.id }) { for m in g.members where !book.groups[i].members.contains(m) { book.groups[i].members.append(m) } }
                    book.groups.removeAll { g in d.contains { $0.id == g.id } }
                }
                r.done += 1
            } catch { r.failures.append("\(CNBackend.title(f)) : \(error.localizedDescription)") }
            progress(n + 1); Thread.sleep(forTimeInterval: 0.02)
        }
        return r
    }
}

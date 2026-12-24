// mCONTACTS : nettoyage. Ce fichier cherche les problèmes et propose des corrections ; il n'écrit rien.
import Foundation

enum Fix: Equatable {
    case tidy(Person)                                     // la fiche telle qu'elle doit devenir
    case mergePeople(keep: Person, drop: [Person])
    case mergeGroups(keep: ContactGroup, drop: [ContactGroup])
    case deleteGroup(ContactGroup)
    case deletePerson(Person)
    var order: Int { switch self { case .tidy: 0; case .mergePeople: 1; case .mergeGroups: 2; case .deletePerson: 3; case .deleteGroup: 4 } }
}

struct Issue: Identifiable, Equatable {
    enum Kind: String, CaseIterable {
        case groups, people, values, phones, spaces          // sûrs : cochés d'office
        case groupsAcross, peopleMaybe, blank, emptyGroups   // à vérifier : jamais cochés d'office
        var safe: Bool { [.groups, .people, .values, .phones, .spaces].contains(self) }
    }
    var id: String; var kind: Kind; var title: String; var detail: String; var fix: Fix
}

enum Cleaner {
    /// `book` contient les fiches brutes : une par compte, non réunies par macOS.
    static func scan(_ book: Book, code: String = "33") -> [Issue] {
        var out: [Issue] = []
        let accountName = Dictionary(book.accounts.map { ($0.id, $0.name) }, uniquingKeysWith: { a, _ in a })
        func key(_ s: String) -> String { fold(squeeze(s)) }

        // Groupes de même nom : dans un même compte (sûr), puis d'un compte à l'autre (à vérifier).
        for (_, same) in Dictionary(grouping: book.groups.filter { !key($0.name).isEmpty }, by: { key($0.name) }).sorted(by: { $0.key < $1.key }) where same.count > 1 {
            var survivors: [ContactGroup] = []
            for (_, local) in Dictionary(grouping: same, by: \.account).sorted(by: { $0.key < $1.key }) {
                let s = local.sorted { ($0.members.count, $1.id) > ($1.members.count, $0.id) }
                survivors.append(s[0])
                if s.count > 1 {
                    let union = Set(s.flatMap(\.members))
                    out.append(Issue(id: "g:" + s.map(\.id).joined(separator: "|"), kind: .groups, title: s[0].name,
                                     detail: L.t("clean.groupDetail", s.map { String($0.members.count) }.joined(separator: " + "), String(union.count), accountName[s[0].account] ?? ""),
                                     fix: .mergeGroups(keep: s[0], drop: Array(s.dropFirst()))))
                }
            }
            if survivors.count > 1 {
                survivors.sort { ($0.members.count, $1.id) > ($1.members.count, $0.id) }
                out.append(Issue(id: "x:" + survivors.map(\.id).joined(separator: "|"), kind: .groupsAcross, title: survivors[0].name,
                                 detail: L.t("clean.acrossDetail", survivors.dropFirst().map { accountName[$0.account] ?? "" }.joined(separator: ", "), accountName[survivors[0].account] ?? ""),
                                 fix: .mergeGroups(keep: survivors[0], drop: Array(survivors.dropFirst()))))
            }
        }

        // Fiches en double, dans un même compte.
        for (_, local) in Dictionary(grouping: book.people, by: { $0.accounts.first ?? "" }).sorted(by: { $0.key < $1.key }) {
            let named = local.filter { !key($0.fullName.isEmpty ? $0.org : $0.fullName).isEmpty }
            for (_, same) in Dictionary(grouping: named, by: { key($0.fullName.isEmpty ? "org " + $0.org : $0.fullName) }).sorted(by: { $0.key < $1.key }) where same.count > 1 {
                var clusters: [[Person]] = []
                for p in same {
                    let hits = clusters.indices.filter { clusters[$0].contains { related($0, p, code) } }
                    var merged = [p]
                    for i in hits.reversed() { merged = clusters.remove(at: i) + merged }
                    clusters.append(merged)
                }
                for c in clusters where c.count > 1 {
                    let s = ranked(c)
                    out.append(Issue(id: "p:" + s.map(\.id).joined(separator: "|"), kind: sureTwins(c) ? .people : .peopleMaybe, title: s[0].name,
                                     detail: L.t("clean.peopleDetail", String(c.count), shown(s)), fix: .mergePeople(keep: s[0], drop: Array(s.dropFirst()))))
                }
                if clusters.count > 1 {
                    let s = ranked(clusters.map { ranked($0)[0] })
                    out.append(Issue(id: "m:" + s.map(\.id).joined(separator: "|"), kind: .peopleMaybe, title: s[0].name,
                                     detail: L.t("clean.maybeDetail", String(s.count), shown(s)), fix: .mergePeople(keep: s[0], drop: Array(s.dropFirst()))))
                }
            }
        }

        for p in book.people {
            if p.isBlank { out.append(Issue(id: "b:" + p.id, kind: .blank, title: L.t("clean.noName"), detail: accountName[p.accounts.first ?? ""] ?? "", fix: .deletePerson(p))); continue }
            var a = p
            a.phones = unique(p.phones) { Phone.key($0, code: code) }
            a.emails = unique(p.emails) { fold($0) }
            if a.phones.count + a.emails.count < p.phones.count + p.emails.count {
                let gone = p.phones.count + p.emails.count - a.phones.count - a.emails.count
                out.append(Issue(id: "v:" + p.id, kind: .values, title: p.name, detail: L.t("clean.valuesDetail", String(gone)), fix: .tidy(a)))
            }
            var b = p
            b.phones = p.phones.map { var v = $0; v.value = Phone.pretty(v.value); return v }
            if let i = b.phones.indices.first(where: { b.phones[$0].value != p.phones[$0].value }) {
                out.append(Issue(id: "f:" + p.id, kind: .phones, title: p.name, detail: "\(p.phones[i].value) → \(b.phones[i].value)", fix: .tidy(b)))
            }
            var c = p
            c.given = squeeze(p.given); c.family = squeeze(p.family); c.org = squeeze(p.org); c.job = squeeze(p.job)
            if c != p { out.append(Issue(id: "s:" + p.id, kind: .spaces, title: c.name, detail: L.t("clean.spacesDetail"), fix: .tidy(c))) }
        }
        for g in book.groups where g.members.isEmpty && !out.contains(where: { if case let .mergeGroups(k, d) = $0.fix { return k.id == g.id || d.contains { $0.id == g.id } }; return false }) {
            out.append(Issue(id: "e:" + g.id, kind: .emptyGroups, title: g.name, detail: accountName[g.account] ?? "", fix: .deleteGroup(g)))
        }
        return out
    }

    static func unique(_ v: [Val], _ key: (String) -> String) -> [Val] { var seen = Set<String>(); return v.filter { seen.insert(key($0.value)).inserted } }
    static func richness(_ p: Person) -> Int {
        p.phones.count + p.emails.count + p.addresses.count + p.relations.count + [p.org, p.job, p.nickname].filter { !$0.isEmpty }.count + (p.day == nil ? 0 : 1) + (p.thumb == nil ? 0 : 1)
    }
    static func ranked(_ c: [Person]) -> [Person] { c.sorted { (richness($0), $1.id) > (richness($1), $0.id) } }
    static func shown(_ c: [Person]) -> String { c.map { $0.phones.first?.value ?? $0.emails.first?.value ?? L.t("clean.noDetail") }.joined(separator: " / ") }
    static func related(_ a: Person, _ b: Person, _ code: String) -> Bool {
        !Set(a.phones.map { Phone.key($0.value, code: code) }).isDisjoint(with: b.phones.map { Phone.key($0.value, code: code) })
            || !Set(a.emails.map { fold($0.value) }).isDisjoint(with: b.emails.map { fold($0.value) })
    }
    /// Sûr seulement si aucune information ne se contredit : la fusion n'a alors rien à écarter.
    static func sureTwins(_ c: [Person]) -> Bool {
        func agree(_ f: (Person) -> String) -> Bool { Set(c.map { fold(squeeze(f($0))) }.filter { !$0.isEmpty }).count <= 1 }
        return agree(\.org) && agree(\.job) && agree(\.nickname) && agree { $0.day == nil ? "" : "\($0.day!)/\($0.month ?? 0)/\($0.year ?? 0)" } && c.filter { $0.thumb != nil }.count <= 1
    }
    /// Fiche réunie (dans l'aperçu et le carnet d'essai ; l'écriture réelle est dans CNBackend).
    static func union(_ keep: Person, _ drop: [Person], code: String = "33") -> Person {
        var k = keep
        for d in drop {
            if k.org.isEmpty { k.org = d.org }; if k.job.isEmpty { k.job = d.job }; if k.nickname.isEmpty { k.nickname = d.nickname }
            if k.day == nil { k.day = d.day; k.month = d.month; k.year = d.year }
            if k.thumb == nil { k.thumb = d.thumb }
            k.phones += d.phones; k.emails += d.emails
            k.addresses += d.addresses.filter { a in !k.addresses.contains { fold($0.line) == fold(a.line) } }
            k.relations += d.relations.filter { r in !k.relations.contains { fold($0.value) == fold(r.value) } }
        }
        k.phones = unique(k.phones) { Phone.key($0, code: code) }; k.emails = unique(k.emails) { fold($0) }
        return k
    }
    /// Deux corrections ne touchent jamais la même fiche avec un état périmé : les retouches d'une même fiche sont réunies.
    static func plan(_ issues: [Issue], in book: Book, code: String = "33") -> [Fix] {
        var tidied: [String: Person] = [:], other: [Fix] = [], order: [String] = []
        let origin = Dictionary(book.people.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        for i in issues {
            guard case let .tidy(p) = i.fix, let o = origin[p.id] else { if case .tidy = i.fix {} else { other.append(i.fix) }; continue }
            var t = tidied[p.id] ?? o
            if tidied[p.id] == nil { order.append(p.id) }
            switch i.kind {
            case .values: let ph = Set(p.phones.map(\.id)), em = Set(p.emails.map(\.id)); t.phones.removeAll { !ph.contains($0.id) }; t.emails.removeAll { !em.contains($0.id) }
            case .phones: t.phones = t.phones.map { var v = $0; v.value = Phone.pretty(v.value); return v }
            default: t.given = p.given; t.family = p.family; t.org = p.org; t.job = p.job
            }
            tidied[p.id] = t
        }
        return (order.compactMap { tidied[$0] }.map(Fix.tidy) + other).enumerated().sorted { ($0.element.order, $0.offset) < ($1.element.order, $1.offset) }.map(\.element)
    }
}
